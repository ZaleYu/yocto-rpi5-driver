#!/usr/bin/env bash

# Collect small text evidence without copying large WIC or build artifacts.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -d "${DEPLOY_DIR}" ]]; then
    echo "ERROR: Build output is not ready." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

{
    echo "Raspberry Pi Button Integration Build Summary"
    echo "============================================="
    echo
    echo "Generated at:       $(date --iso-8601=seconds)"
    echo "MACHINE:            ${MACHINE}"
    echo "Image:              ${IMAGE_RECIPE}"
    echo "Driver repository:  ${DRIVER_GIT_URL}"
    echo "Driver SRCREV:      ${DRIVER_GIT_SRCREV}"
    echo "Driver recipe:      ${DRIVER_RECIPE}"
    echo "Module package:     ${MODULE_PACKAGE}"
    echo "Overlay recipe:     ${OVERLAY_RECIPE}"
    echo "Overlay file:       ${OVERLAY_FILE}"
    echo "Test package:       ${TEST_RECIPE}"
    echo "Validation service: ${VALIDATION_SERVICE}"
    echo "GPIO:               ${GPIO_NUMBER}"
    echo "Input name:         ${INPUT_DEVICE_NAME}"
    echo "Build directory:    ${BUILD_DIR}"
    echo "Deploy directory:   ${DEPLOY_DIR}"
    echo
    echo "Poky commit: $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo "meta-raspberrypi commit: $(
        git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD
    )"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers \
    > "${OUTPUT_DIR}/layers.txt"

for recipe in \
    "${DRIVER_RECIPE}" \
    "${OVERLAY_RECIPE}" \
    "${TEST_RECIPE}"; do

    bitbake-layers show-recipes "${recipe}" \
        > "${OUTPUT_DIR}/${recipe}-discovery.txt"
done

{
    bitbake -e "${DRIVER_RECIPE}" |
        grep -E \
            '^(SRC_URI|SRCREV|S|PV|KERNEL_MODULE_AUTOLOAD)=' ||
        true

    bitbake -e "${OVERLAY_RECIPE}" |
        grep -E '^(SRC_URI|SRCREV|S|B|DEPENDS)=' ||
        true

    bitbake -e "${IMAGE_RECIPE}" |
        grep -E \
            '^(IMAGE_BOOT_FILES|RPI_EXTRA_CONFIG|IMAGE_INSTALL)=' ||
        true
} > "${OUTPUT_DIR}/resolved-integration-variables.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${MODULE_PACKAGE}" \
        > "${OUTPUT_DIR}/driver-package-files.txt" ||
        true

    oe-pkgdata-util list-pkg-files "${TEST_RECIPE}" \
        > "${OUTPUT_DIR}/test-package-files.txt" ||
        true
fi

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

if [[ -f "${MANIFEST_PATH}" ]]; then
    grep -E \
        "^(${MODULE_PACKAGE}|${TEST_RECIPE})([[:space:]]|$)" \
        "${MANIFEST_PATH}" \
        > "${OUTPUT_DIR}/image-manifest-entries.txt" ||
        true
fi

if [[ -f "${DEPLOY_DIR}/bootfiles/config.txt" ]]; then
    grep -E '^(dtoverlay=rpi-button|dtparam=)' \
        "${DEPLOY_DIR}/bootfiles/config.txt" \
        > "${OUTPUT_DIR}/boot-config-entries.txt" ||
        true
fi

if [[ -f "${DEPLOY_DIR}/${OVERLAY_FILE}" ]]; then
    {
        echo "Path: ${DEPLOY_DIR}/${OVERLAY_FILE}"
        file "${DEPLOY_DIR}/${OVERLAY_FILE}"

        if command -v fdtdump >/dev/null 2>&1; then
            fdtdump "${DEPLOY_DIR}/${OVERLAY_FILE}" 2>/dev/null |
                grep -E \
                    'compatible|button-gpios|rpi-button' ||
                true
        fi
    } > "${OUTPUT_DIR}/overlay-info.txt"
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
