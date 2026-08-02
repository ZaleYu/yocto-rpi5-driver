#!/usr/bin/env bash

# Build only the Git-sourced Raspberry Pi button kernel module.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/validation/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ]]; then
    echo "ERROR: Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

"${SCRIPT_DIR}/validation/validate-boot-validation-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"
bitbake "${DRIVER_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${DRIVER_RECIPE}"
    echo "MODULE=${MODULE_NAME}"
    echo "MODULE_PACKAGE=${MODULE_PACKAGE}"
    echo "DRIVER_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
} > "${OUTPUT_DIR}/last-driver-build.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${MODULE_PACKAGE}" \
        > "${OUTPUT_DIR}/driver-package-files.txt" ||
        true
fi

echo "Button Driver build completed."
