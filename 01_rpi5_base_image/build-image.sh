#!/usr/bin/env bash

#
# Build the unmodified Raspberry Pi 5 core-image-base image.
#
# Usage:
#
#   ./build-image.sh
#
# The script assumes setup-workspace.sh has already prepared the source trees,
# bblayers.conf, and local.conf.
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
    echo "ERROR: Build configuration is incomplete in ${BUILD_DIR}" >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

echo "============================================================"
echo "Raspberry Pi 5 Base Image Build"
echo "============================================================"
echo
echo "MACHINE:      ${MACHINE}"
echo "DISTRO:       ${DISTRO}"
echo "IMAGE_RECIPE: ${IMAGE_RECIPE}"
echo "BUILD_DIR:    ${BUILD_DIR}"
echo

echo "Configured layers:"
bitbake-layers show-layers

echo
BUILD_START="$(date --iso-8601=seconds)"
echo "Build started at ${BUILD_START}"
echo

bitbake "${IMAGE_RECIPE}"

BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "MACHINE=${MACHINE}"
    echo "DISTRO=${DISTRO}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
    echo "DEPLOY_DIR=${DEPLOY_DIR}"
} > "${OUTPUT_DIR}/last-build.txt"

echo
echo "Validating generated artifacts..."
"${SCRIPT_DIR}/validation/validate-artifacts.sh"

echo
echo "Collecting build evidence..."
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "============================================================"
echo "Build completed successfully"
echo "============================================================"
echo
echo "Deploy directory:"
echo "    ${DEPLOY_DIR}"
echo
echo "Next steps:"
echo
echo "    ./validation/validate-artifacts.sh"
echo "    ./flash-image.sh /dev/sdX"
