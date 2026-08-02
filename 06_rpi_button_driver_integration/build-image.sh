#!/usr/bin/env bash

# Build core-image-base with Driver, overlay, test tools, and validation service.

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

"${SCRIPT_DIR}/validation/validate-integration-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"
bitbake "${IMAGE_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "MACHINE=${MACHINE}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
    echo "DRIVER_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "MODULE_PACKAGE=${MODULE_PACKAGE}"
    echo "OVERLAY_FILE=${OVERLAY_FILE}"
    echo "TEST_RECIPE=${TEST_RECIPE}"
    echo "VALIDATION_SERVICE=${VALIDATION_SERVICE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "DEPLOY_DIR=${DEPLOY_DIR}"
} > "${OUTPUT_DIR}/last-image-build.txt"

"${SCRIPT_DIR}/validation/validate-artifacts.sh"
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "Raspberry Pi button Driver image build completed."
echo "Deploy directory: ${DEPLOY_DIR}"
