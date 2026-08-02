#!/usr/bin/env bash

# Collect small text evidence without copying large image artifacts.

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
    echo "Local-Source Kernel Module Build Summary"
    echo "========================================"
    echo
    echo "Generated at:     $(date --iso-8601=seconds)"
    echo "Project:          ${PROJECT_NAME}"
    echo "MACHINE:          ${MACHINE}"
    echo "Image:            ${IMAGE_RECIPE}"
    echo "Module recipe:    ${MODULE_RECIPE}"
    echo "Module name:      ${MODULE_NAME}"
    echo "Module package:   ${MODULE_PACKAGE}"
    echo "Test package:     ${TEST_RECIPE}"
    echo "Device node:      ${DEVICE_NODE}"
    echo "Build directory:  ${BUILD_DIR}"
    echo "Deploy directory: ${DEPLOY_DIR}"
    echo
    echo "Poky commit: $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo "meta-raspberrypi commit: $(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers > "${OUTPUT_DIR}/layers.txt"
bitbake-layers show-recipes "${MODULE_RECIPE}" \
    > "${OUTPUT_DIR}/module-recipe-discovery.txt"
bitbake-layers show-recipes "${TEST_RECIPE}" \
    > "${OUTPUT_DIR}/test-recipe-discovery.txt"

{
    bitbake -e "${MODULE_RECIPE}" |
        grep -E '^(KERNEL_MODULE_AUTOLOAD|PN|PV|S)=' || true
    bitbake -e "${TEST_RECIPE}" |
        grep -E '^(PN|PV|RDEPENDS(:[^=]+)?)=' || true
} > "${OUTPUT_DIR}/resolved-recipe-variables.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${MODULE_PACKAGE}" \
        > "${OUTPUT_DIR}/module-package-files.txt" || true
    oe-pkgdata-util list-pkg-files "${TEST_RECIPE}" \
        > "${OUTPUT_DIR}/test-package-files.txt" || true
fi

find -L "${DEPLOY_DIR}" -maxdepth 1 \( -type f -o -type l \) \
    -printf '%f\n' | sort > "${OUTPUT_DIR}/deploy-artifacts.txt"

MANIFEST_PATH="$(
    find -L "${DEPLOY_DIR}" -maxdepth 1 -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
)"

if [[ -n "${MANIFEST_PATH}" ]]; then
    grep -E "^(${MODULE_PACKAGE}|${TEST_RECIPE})([[:space:]]|$)" \
        "${MANIFEST_PATH}" > "${OUTPUT_DIR}/image-manifest-entries.txt" || true
fi

ROOTFS_DIR="$(
    find "${BUILD_DIR}/tmp/work" -type d \
        -path "*/${IMAGE_RECIPE}/*/rootfs" -print 2>/dev/null |
        sort | tail -n 1
)"

if [[ -n "${ROOTFS_DIR}" ]]; then
    MODULE_PATH="$(find "${ROOTFS_DIR}/lib/modules" -type f \
        -name "${MODULE_FILE}*" -print -quit 2>/dev/null)"

    if [[ -n "${MODULE_PATH}" ]]; then
        {
            echo "Path: ${MODULE_PATH}"
            file "${MODULE_PATH}"
            if command -v modinfo >/dev/null 2>&1; then
                modinfo "${MODULE_PATH}"
            fi
        } > "${OUTPUT_DIR}/installed-module-info.txt"
    fi

    AUTOLOAD_FILE="$(grep -RFl "${MODULE_NAME}" \
        "${ROOTFS_DIR}/etc/modules-load.d" 2>/dev/null |
        head -n 1 || true)"

    if [[ -n "${AUTOLOAD_FILE}" ]]; then
        {
            echo "Path: ${AUTOLOAD_FILE}"
            cat "${AUTOLOAD_FILE}"
        } > "${OUTPUT_DIR}/module-autoload-config.txt"
    fi
fi

CHECKSUM_INPUTS=()
for pattern in \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2" \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap" \
    "${IMAGE_RECIPE}-${MACHINE}*.manifest"; do
    ARTIFACT="$(find -L "${DEPLOY_DIR}" -maxdepth 1 -type f \
        -name "${pattern}" -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }')"
    [[ -n "${ARTIFACT}" ]] && CHECKSUM_INPUTS+=("${ARTIFACT}")
done

if [[ "${#CHECKSUM_INPUTS[@]}" -gt 0 ]]; then
    sha256sum "${CHECKSUM_INPUTS[@]}" > "${OUTPUT_DIR}/sha256sums.txt"
fi

echo "Build evidence collected in ${OUTPUT_DIR}"
