#!/usr/bin/env bash

# Collect small source-provenance and build evidence files.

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
    echo "Git-Sourced Kernel Module Build Summary"
    echo "======================================="
    echo
    echo "Generated at:       $(date --iso-8601=seconds)"
    echo "MACHINE:            ${MACHINE}"
    echo "Image:              ${IMAGE_RECIPE}"
    echo "Driver repository:  ${DRIVER_GIT_URL}"
    echo "Driver branch:      ${DRIVER_GIT_BRANCH}"
    echo "Driver SRCREV:      ${DRIVER_GIT_SRCREV}"
    echo "Driver subdir:      ${DRIVER_GIT_SUBDIR}"
    echo "Module package:     ${MODULE_PACKAGE}"
    echo "Test package:       ${TEST_RECIPE}"
    echo "Build directory:    ${BUILD_DIR}"
    echo "Deploy directory:   ${DEPLOY_DIR}"
    echo
    echo "Poky commit: $(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo "meta-raspberrypi commit: $(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/build-summary.txt"

bitbake-layers show-layers > "${OUTPUT_DIR}/layers.txt"
bitbake-layers show-recipes "${MODULE_RECIPE}" \
    > "${OUTPUT_DIR}/module-recipe-discovery.txt"

{
    bitbake -e "${MODULE_RECIPE}" |
        grep -E '^(SRC_URI|SRCREV|S|PV|KERNEL_MODULE_AUTOLOAD)=' || true
} > "${OUTPUT_DIR}/resolved-git-variables.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${MODULE_PACKAGE}" \
        > "${OUTPUT_DIR}/module-package-files.txt" || true
    oe-pkgdata-util list-pkg-files "${TEST_RECIPE}" \
        > "${OUTPUT_DIR}/test-package-files.txt" || true
fi

MANIFEST_PATH="$(
    find -L "${DEPLOY_DIR}" -maxdepth 1 -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
)"

if [[ -f "${MANIFEST_PATH}" ]]; then
    grep -E "^(${MODULE_PACKAGE}|${TEST_RECIPE})([[:space:]]|$)" \
        "${MANIFEST_PATH}" \
        > "${OUTPUT_DIR}/image-manifest-entries.txt" || true
fi

find -L "${DEPLOY_DIR}" -maxdepth 1 \( -type f -o -type l \) \
    -printf '%f\n' | sort > "${OUTPUT_DIR}/deploy-artifacts.txt"

CHECKSUM_INPUTS=()
for pattern in \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2" \
    "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap" \
    "${IMAGE_RECIPE}-${MACHINE}*.manifest"; do
    artifact="$(
        find -L "${DEPLOY_DIR}" -maxdepth 1 -type f -name "${pattern}" \
            -printf '%T@ %p\n' 2>/dev/null |
            sort -nr | head -n 1 |
            awk '{ $1=""; sub(/^ /, ""); print }'
    )"
    [[ -n "${artifact}" ]] && CHECKSUM_INPUTS+=("${artifact}")
done

if [[ ${#CHECKSUM_INPUTS[@]} -gt 0 ]]; then
    sha256sum "${CHECKSUM_INPUTS[@]}" \
        > "${OUTPUT_DIR}/sha256sums.txt"
fi

echo "Build evidence collected in ${OUTPUT_DIR}"
