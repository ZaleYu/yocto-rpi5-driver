#!/usr/bin/env bash

# Build only the reusable boot-validation framework package.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=environment.conf
source "${SCRIPT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/validation/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ]]; then
    echo "ERROR: Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

"${SCRIPT_DIR}/validation/validate-boot-validation-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"
bitbake "${BOOT_VALIDATION_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${BOOT_VALIDATION_RECIPE}"
    echo "SERVICE=${BOOT_VALIDATION_SERVICE}"
    echo "FAILURE_SERVICE=${BOOT_FAILURE_SERVICE}"
    echo "RESULT_FILE=${BOOT_VALIDATION_RESULT_FILE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
} > "${OUTPUT_DIR}/last-boot-validation-build.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${BOOT_VALIDATION_RECIPE}" \
        > "${OUTPUT_DIR}/boot-validation-package-files.txt" || true
fi

echo
echo "Boot-validation framework build completed."
