#!/usr/bin/env bash

#
# Collect small text-based build evidence for GitHub documentation.
#
# Generated files are stored in validation/output/. Large image, kernel, and
# package files remain in the external Yocto build workspace.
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
    echo "Raspberry Pi 5 Base Image Build Summary"
    echo "======================================="
    echo
    echo "Generated at: $(date --iso-8601=seconds)"
    echo "Project:      ${PROJECT_NAME}"
    echo "Yocto:        ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_VERSION}"
    echo "MACHINE:      ${MACHINE}"
    echo "DISTRO:       ${DISTRO}"
    echo "Image:        ${IMAGE_RECIPE}"
    echo "Build dir:    ${BUILD_DIR}"
    echo "Deploy dir:   ${DEPLOY_DIR}"
    echo
    echo "Poky commit:"
    echo "    $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo
    echo "meta-raspberrypi commit:"
    echo "    $(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers > "${OUTPUT_DIR}/layers.txt"

find -L "${DEPLOY_DIR}" \
    -maxdepth 1 \
    \( -type f -o -type l \) \
    -printf '%f\n' |
    sort > "${OUTPUT_DIR}/deploy-artifacts.txt"

MANIFEST_PATH="$({
    find -L "${DEPLOY_DIR}" \
        -maxdepth 1 \
        -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
        -printf '%T@ %p\n' 2>/dev/null || true
} | sort -nr | head -n 1 | awk '{ $1=""; sub(/^ /, ""); print }')"

if [[ -n "${MANIFEST_PATH}" && -f "${MANIFEST_PATH}" ]]; then
    cp "${MANIFEST_PATH}" "${OUTPUT_DIR}/image-manifest.txt"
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
    sha256sum "${CHECKSUM_INPUTS[@]}" > "${OUTPUT_DIR}/sha256sums.txt"
fi

echo "Build evidence collected in:"
echo "    ${OUTPUT_DIR}"
