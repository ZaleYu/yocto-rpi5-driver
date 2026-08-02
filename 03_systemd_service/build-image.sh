#!/usr/bin/env bash

#
# Build core-image-base with systemd and the zale-hello service package.
#
# Usage:
#
#   ./build-image.sh
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/validation/output"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ]]; then
    echo "ERROR: Poky is not prepared at ${POKY_DIR}" >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

if [[ ! -f "${BUILD_DIR}/conf/local.conf" ||
      ! -f "${BUILD_DIR}/conf/bblayers.conf" ]]; then
    echo "ERROR: Build configuration is incomplete." >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

echo "============================================================"
echo "Raspberry Pi 5 Image with systemd Service"
echo "============================================================"
echo
echo "MACHINE:      ${MACHINE}"
echo "DISTRO:       ${DISTRO}"
echo "INIT_MANAGER: ${INIT_MANAGER_NAME}"
echo "IMAGE_RECIPE: ${IMAGE_RECIPE}"
echo "PACKAGE:      ${APPLICATION_RECIPE}"
echo "SERVICE:      ${SERVICE_NAME}"
echo

"${SCRIPT_DIR}/validation/validate-service-metadata.sh"

BUILD_START="$(date --iso-8601=seconds)"

bitbake "${IMAGE_RECIPE}"

BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "MACHINE=${MACHINE}"
    echo "DISTRO=${DISTRO}"
    echo "INIT_MANAGER=${INIT_MANAGER_NAME}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
    echo "APPLICATION_RECIPE=${APPLICATION_RECIPE}"
    echo "SERVICE=${SERVICE_NAME}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
    echo "DEPLOY_DIR=${DEPLOY_DIR}"
} > "${OUTPUT_DIR}/last-image-build.txt"

echo
echo "Validating image integration..."
"${SCRIPT_DIR}/validation/validate-artifacts.sh"

echo
echo "Collecting build evidence..."
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "============================================================"
echo "Image build completed successfully"
echo "============================================================"
echo
echo "Deploy directory:"
echo "    ${DEPLOY_DIR}"
echo
echo "Expected target service:"
echo "    ${SERVICE_NAME}"
echo
echo "Expected runtime marker:"
echo "    ${SERVICE_MARKER}"
