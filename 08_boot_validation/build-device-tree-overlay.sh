#!/usr/bin/env bash

# Build and deploy only the custom Raspberry Pi Device Tree overlay.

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
bitbake "${OVERLAY_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${OVERLAY_RECIPE}"
    echo "OVERLAY=${OVERLAY_FILE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "DEPLOY_PATH=${DEPLOY_DIR}/${OVERLAY_FILE}"
} > "${OUTPUT_DIR}/last-overlay-build.txt"

if [[ ! -f "${DEPLOY_DIR}/${OVERLAY_FILE}" ]]; then
    echo "ERROR: Overlay was not deployed to ${DEPLOY_DIR}" >&2
    exit 1
fi

echo "Device Tree overlay build completed."
echo "Deployed overlay: ${DEPLOY_DIR}/${OVERLAY_FILE}"
