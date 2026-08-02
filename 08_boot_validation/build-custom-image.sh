#!/usr/bin/env bash

# Build zale-rpi5-image with the complete Stage 8 boot-validation framework.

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
bitbake "${IMAGE_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "MACHINE=${MACHINE}"
    echo "BASE_IMAGE_RECIPE=${BASE_IMAGE_RECIPE}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
    echo "PACKAGEGROUP_RECIPE=${PACKAGEGROUP_RECIPE}"
    echo "BOOT_VALIDATION_RECIPE=${BOOT_VALIDATION_RECIPE}"
    echo "BOOT_VALIDATION_SERVICE=${BOOT_VALIDATION_SERVICE}"
    echo "DRIVER_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "MODULE_PACKAGE=${MODULE_PACKAGE}"
    echo "OVERLAY_FILE=${OVERLAY_FILE}"
    echo "TEST_RECIPE=${TEST_RECIPE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
    echo "DEPLOY_DIR=${DEPLOY_DIR}"
} > "${OUTPUT_DIR}/last-custom-image-build.txt"

"${SCRIPT_DIR}/validation/validate-artifacts.sh"
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "============================================================"
echo "Stage 8 boot-validation image build completed"
echo "============================================================"
echo
echo "Image recipe:"
echo "    ${IMAGE_RECIPE}"
echo
echo "Deploy directory:"
echo "    ${DEPLOY_DIR}"
