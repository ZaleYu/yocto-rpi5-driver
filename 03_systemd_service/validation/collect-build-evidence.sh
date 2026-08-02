#!/usr/bin/env bash

#
# Collect small text-based evidence for the Stage 3 GitHub project.
#
# Usage:
#
#   ./validation/collect-build-evidence.sh
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=../environment.conf
source "${CONFIG_FILE}"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ]]; then
    echo "ERROR: Poky source tree is missing." >&2
    exit 1
fi

if [[ ! -d "${DEPLOY_DIR}" ]]; then
    echo "ERROR: Deploy directory is missing: ${DEPLOY_DIR}" >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

{
    echo "systemd Service Integration Build Summary"
    echo "========================================="
    echo
    echo "Generated at:     $(date --iso-8601=seconds)"
    echo "Project:          ${PROJECT_NAME}"
    echo "Yocto:            ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_VERSION}"
    echo "MACHINE:          ${MACHINE}"
    echo "DISTRO:           ${DISTRO}"
    echo "Init manager:     ${INIT_MANAGER_NAME}"
    echo "Image:            ${IMAGE_RECIPE}"
    echo "Custom layer:     ${CUSTOM_LAYER_DIR}"
    echo "Package:          ${APPLICATION_RECIPE}"
    echo "Service:          ${SERVICE_NAME}"
    echo "Runtime marker:   ${SERVICE_MARKER}"
    echo "Build directory:  ${BUILD_DIR}"
    echo "Deploy directory: ${DEPLOY_DIR}"
    echo
    echo "Poky commit:"
    echo "    $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo
    echo "meta-raspberrypi commit:"
    echo "    $(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers > "${OUTPUT_DIR}/layers.txt"

bitbake-layers show-recipes "${APPLICATION_RECIPE}" \
    > "${OUTPUT_DIR}/recipe-discovery.txt"

{
    bitbake -e "${IMAGE_RECIPE}" |
        grep -E '^(INIT_MANAGER|DISTRO_FEATURES)=' || true

    bitbake -e "${APPLICATION_RECIPE}" |
        grep -E \
            '^(REQUIRED_DISTRO_FEATURES|SYSTEMD_AUTO_ENABLE|SYSTEMD_SERVICE)=' ||
        true
} > "${OUTPUT_DIR}/resolved-systemd-variables.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${APPLICATION_RECIPE}" \
        > "${OUTPUT_DIR}/package-files.txt" || true
fi

find -L "${DEPLOY_DIR}" \
    -maxdepth 1 \
    \( -type f -o -type l \) \
    -printf '%f\n' |
    sort > "${OUTPUT_DIR}/deploy-artifacts.txt"

MANIFEST_PATH="$(
    find -L "${DEPLOY_DIR}" \
        -maxdepth 1 \
        -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr |
        head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
)"

if [[ -n "${MANIFEST_PATH}" && -f "${MANIFEST_PATH}" ]]; then
    grep -E \
        "^(${APPLICATION_RECIPE}|systemd)([[:space:]]|$)" \
        "${MANIFEST_PATH}" \
        > "${OUTPUT_DIR}/image-manifest-entries.txt" || true
fi

ROOTFS_DIR="$(
    find "${BUILD_DIR}/tmp/work" \
        -type d \
        -path "*/${IMAGE_RECIPE}/*/rootfs" \
        -print 2>/dev/null |
        sort |
        tail -n 1
)"

if [[ -n "${ROOTFS_DIR}" && -d "${ROOTFS_DIR}" ]]; then
    ROOTFS_SERVICE="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/system/${SERVICE_NAME}" \
            -print \
            -quit
    )"

    if [[ -n "${ROOTFS_SERVICE}" && -f "${ROOTFS_SERVICE}" ]]; then
        {
            echo "Installed path: ${ROOTFS_SERVICE}"
            echo
            cat "${ROOTFS_SERVICE}"
        } > "${OUTPUT_DIR}/installed-service-unit.txt"
    fi

    ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -path "*/${SERVICE_TARGET}.wants/${SERVICE_NAME}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${ENABLE_LINK}" && -L "${ENABLE_LINK}" ]]; then
        {
            echo "Enable link: ${ENABLE_LINK}"
            echo "Target: $(readlink "${ENABLE_LINK}")"
        } > "${OUTPUT_DIR}/service-enable-link.txt"
    fi
fi

latest_artifact()
{
    local pattern="$1"

    find -L "${DEPLOY_DIR}" \
        -maxdepth 1 \
        -type f \
        -name "${pattern}" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr |
        head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
}

CHECKSUM_INPUTS=()

for pattern in \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2" \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap" \
    "${IMAGE_RECIPE}-${MACHINE}*.manifest"; do
    ARTIFACT_PATH="$(latest_artifact "${pattern}")"

    if [[ -n "${ARTIFACT_PATH}" && -f "${ARTIFACT_PATH}" ]]; then
        CHECKSUM_INPUTS+=("${ARTIFACT_PATH}")
    fi
done

if [[ "${#CHECKSUM_INPUTS[@]}" -gt 0 ]]; then
    sha256sum "${CHECKSUM_INPUTS[@]}" \
        > "${OUTPUT_DIR}/sha256sums.txt"
fi

echo "Build evidence collected in:"
echo "    ${OUTPUT_DIR}"
