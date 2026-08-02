#!/usr/bin/env bash

#
# Build only the zale-hello application recipe.
#
# Usage:
#
#   ./build-application.sh
#
# This demonstrates recipe compilation and packaging separately from the
# complete image build.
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
echo "Custom Application Recipe Build"
echo "============================================================"
echo
echo "MACHINE: ${MACHINE}"
echo "RECIPE:  ${APPLICATION_RECIPE}"
echo

"${SCRIPT_DIR}/validation/validate-layer.sh"

BUILD_START="$(date --iso-8601=seconds)"

bitbake "${APPLICATION_RECIPE}"

BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${APPLICATION_RECIPE}"
    echo "MACHINE=${MACHINE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
} > "${OUTPUT_DIR}/last-application-build.txt"

echo
echo "============================================================"
echo "Application recipe build completed"
echo "============================================================"
echo
echo "The package has been built."
echo "Run ./build-image.sh to install it into ${IMAGE_RECIPE}."
