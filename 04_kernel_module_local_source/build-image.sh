#!/usr/bin/env bash

# Build core-image-base with the local module and test application installed.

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

"${SCRIPT_DIR}/validation/validate-module-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"
bitbake "${IMAGE_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "MACHINE=${MACHINE}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
    echo "MODULE_PACKAGE=${MODULE_PACKAGE}"
    echo "TEST_RECIPE=${TEST_RECIPE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
    echo "DEPLOY_DIR=${DEPLOY_DIR}"
} > "${OUTPUT_DIR}/last-image-build.txt"

"${SCRIPT_DIR}/validation/validate-artifacts.sh"
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "Image build completed successfully."
echo "Deploy directory: ${DEPLOY_DIR}"
