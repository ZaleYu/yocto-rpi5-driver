#!/usr/bin/env bash

# Build only the interactive test, boot validator, and validation service.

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
bitbake "${TEST_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${TEST_RECIPE}"
    echo "INTERACTIVE_TEST=/usr/bin/${INTERACTIVE_TEST_BINARY}"
    echo "VALIDATOR=/usr/bin/${VALIDATION_BINARY}"
    echo "SERVICE=${VALIDATION_SERVICE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
} > "${OUTPUT_DIR}/last-test-tools-build.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkg-files "${TEST_RECIPE}" \
        > "${OUTPUT_DIR}/test-package-files.txt" ||
        true
fi

echo "Button test tools build completed."
