#!/usr/bin/env bash

# Build only the custom product packagegroup and its runtime dependencies.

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
bitbake "${PACKAGEGROUP_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${PACKAGEGROUP_RECIPE}"
    echo "MACHINE=${MACHINE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
} > "${OUTPUT_DIR}/last-packagegroup-build.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    for package_name in \
        "${PACKAGEGROUP_RECIPE}" \
        "${PACKAGEGROUP_RECIPE}-runtime" \
        "${PACKAGEGROUP_RECIPE}-validation"; do

        oe-pkgdata-util list-pkg-files "${package_name}" \
            > "${OUTPUT_DIR}/${package_name}-files.txt" || true
    done
fi

echo
echo "Custom packagegroup build completed."
