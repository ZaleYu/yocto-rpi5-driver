#!/usr/bin/env bash

# Build only the local userspace test application.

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

"${SCRIPT_DIR}/validation/validate-git-source-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"
bitbake "${TEST_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${TEST_RECIPE}"
    echo "TARGET_PATH=${TEST_TARGET_PATH}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
} > "${OUTPUT_DIR}/last-test-application-build.txt"

echo
echo "Test application build completed."
