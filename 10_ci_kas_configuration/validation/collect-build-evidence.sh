#!/usr/bin/env bash

# Collect GitHub-friendly metadata and artifact evidence without copying large
# WIC images, downloads, sstate-cache, or the Build Directory into the repo.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=../environment.conf
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -d "${DEPLOY_DIR}" ]]; then
    echo "ERROR: Stage 10 build output is not ready." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

{
    echo "Raspberry Pi 5 Boot Validation Build Summary"
    echo "============================================="
    echo
    echo "Generated at:          $(date --iso-8601=seconds)"
    echo "Project:               ${PROJECT_NAME}"
    echo "Yocto:                 ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_VERSION}"
    echo "MACHINE:               ${MACHINE}"
    echo "DISTRO:                ${DISTRO}"
    echo "Init manager:          ${INIT_MANAGER_NAME}"
    echo "Custom image:          ${IMAGE_RECIPE}"
    echo "Packagegroup:          ${PACKAGEGROUP_RECIPE}"
    echo "Image identity:        ${IMAGE_RELEASE_RECIPE}"
    echo "Boot validation:       ${BOOT_VALIDATION_RECIPE}"
    echo "Main service:          ${BOOT_VALIDATION_SERVICE}"
    echo "Failure service:       ${BOOT_FAILURE_SERVICE}"
    echo "Result file:           ${BOOT_VALIDATION_RESULT_FILE}"
    echo "Failure diagnostics:   ${BOOT_FAILURE_DIAGNOSTICS}"
    echo "Driver SRCREV:         ${DRIVER_GIT_SRCREV}"
    echo "Module package:        ${MODULE_PACKAGE}"
    echo "Overlay file:          ${OVERLAY_FILE}"
    echo "Test package:          ${TEST_RECIPE}"
    echo "Build directory:       ${BUILD_DIR}"
    echo "Deploy directory:      ${DEPLOY_DIR}"
    echo
    echo "Poky commit:"
    echo "    $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo
    echo "meta-raspberrypi commit:"
    echo "    $(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers \
    > "${OUTPUT_DIR}/layers.txt"

for recipe in \
    "${DRIVER_RECIPE}" \
    "${OVERLAY_RECIPE}" \
    "${TEST_RECIPE}" \
    "${IMAGE_RELEASE_RECIPE}" \
    "${BOOT_VALIDATION_RECIPE}" \
    "${PACKAGEGROUP_RECIPE}" \
    "${IMAGE_RECIPE}"; do

    bitbake-layers show-recipes "${recipe}" \
        > "${OUTPUT_DIR}/${recipe}-discovery.txt"
done

{
    echo "[Boot-validation recipe variables]"
    bitbake -e "${BOOT_VALIDATION_RECIPE}" |
        grep -E \
            '^(PN|PV|RDEPENDS(:[^=]+)?|SYSTEMD_SERVICE|SYSTEMD_AUTO_ENABLE)=' ||
        true

    echo
    echo "[Packagegroup variables]"
    bitbake -e "${PACKAGEGROUP_RECIPE}" |
        grep -E \
            '^(PACKAGE_ARCH|PACKAGES|RDEPENDS:packagegroup-zale-rpi5([^=]*)?)=' ||
        true

    echo
    echo "[Custom image variables]"
    bitbake -e "${IMAGE_RECIPE}" |
        grep -E \
            '^(IMAGE_INSTALL|IMAGE_BOOT_FILES|IMAGE_ROOTFS_EXTRA_SPACE|RPI_EXTRA_CONFIG|MACHINE|DISTRO|INIT_MANAGER)=' ||
        true
} > "${OUTPUT_DIR}/resolved-boot-validation-variables.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    for package_name in \
        "${BOOT_VALIDATION_RECIPE}" \
        "${PACKAGEGROUP_RECIPE}" \
        "${PACKAGEGROUP_RECIPE}-runtime" \
        "${PACKAGEGROUP_RECIPE}-validation" \
        "${IMAGE_RELEASE_RECIPE}" \
        "${MODULE_PACKAGE}" \
        "${TEST_RECIPE}"; do

        oe-pkgdata-util list-pkg-files "${package_name}" \
            > "${OUTPUT_DIR}/${package_name}-files.txt" || true
    done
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
        "^(${PACKAGEGROUP_RECIPE}|${PACKAGEGROUP_RECIPE}-runtime|${PACKAGEGROUP_RECIPE}-validation|${IMAGE_RELEASE_RECIPE}|${BOOT_VALIDATION_RECIPE}|${MODULE_PACKAGE}|${TEST_RECIPE})([[:space:]]|$)" \
        "${MANIFEST_PATH}" \
        > "${OUTPUT_DIR}/image-manifest-entries.txt" || true
fi

if [[ -f "${DEPLOY_DIR}/bootfiles/config.txt" ]]; then
    grep -E '^(dtoverlay=rpi-button|dtparam=)' \
        "${DEPLOY_DIR}/bootfiles/config.txt" \
        > "${OUTPUT_DIR}/boot-config-entries.txt" || true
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
    if [[ -f "${ROOTFS_DIR}${IMAGE_RELEASE_FILE}" ]]; then
        cp "${ROOTFS_DIR}${IMAGE_RELEASE_FILE}" \
            "${OUTPUT_DIR}/installed-zale-image-release.txt"
    fi

    for unit_name in \
        "${BOOT_VALIDATION_SERVICE}" \
        "${BOOT_FAILURE_SERVICE}"; do

        unit_path="$(
            find "${ROOTFS_DIR}" \
                -type f \
                -path "*/systemd/system/${unit_name}" \
                -print \
                -quit 2>/dev/null
        )"

        if [[ -n "${unit_path}" && -f "${unit_path}" ]]; then
            {
                echo "Installed path: ${unit_path}"
                echo
                cat "${unit_path}"
            } > "${OUTPUT_DIR}/installed-${unit_name}.txt"
        fi
    done

    if [[ -f "${ROOTFS_DIR}${BOOT_VALIDATION_CONFIG}" ]]; then
        cp "${ROOTFS_DIR}${BOOT_VALIDATION_CONFIG}" \
            "${OUTPUT_DIR}/installed-boot-validation.conf.txt"
    fi
fi

CHECKSUM_INPUTS=()

for pattern in \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2" \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap" \
    "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
    "${OVERLAY_FILE}"; do

    artifact="$(
        find -L "${DEPLOY_DIR}" \
            -maxdepth 1 \
            -type f \
            -name "${pattern}" \
            -printf '%T@ %p\n' 2>/dev/null |
            sort -nr |
            head -n 1 |
            awk '{ $1=""; sub(/^ /, ""); print }'
    )"

    if [[ -n "${artifact}" ]]; then
        CHECKSUM_INPUTS+=("${artifact}")
    fi
done

if [[ ${#CHECKSUM_INPUTS[@]} -gt 0 ]]; then
    sha256sum "${CHECKSUM_INPUTS[@]}" \
        > "${OUTPUT_DIR}/sha256sums.txt"
fi

echo "Build evidence collected in ${OUTPUT_DIR}"
