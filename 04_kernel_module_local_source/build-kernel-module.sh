#!/usr/bin/env bash

# Build only the local-source out-of-tree kernel-module recipe.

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
bitbake "${MODULE_RECIPE}"
BUILD_END="$(date --iso-8601=seconds)"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "RECIPE=${MODULE_RECIPE}"
    echo "MODULE=${MODULE_NAME}"
    echo "EXPECTED_PACKAGE=${MODULE_PACKAGE}"
    echo "BUILD_START=${BUILD_START}"
    echo "BUILD_END=${BUILD_END}"
    echo "BUILD_DIR=${BUILD_DIR}"
} > "${OUTPUT_DIR}/last-module-build.txt"

if command -v oe-pkgdata-util >/dev/null 2>&1; then
    oe-pkgdata-util list-pkgs |
        grep -E "^${MODULE_PACKAGE}([[:space:]]|$)" \
        > "${OUTPUT_DIR}/module-package-discovery.txt" || true

    oe-pkgdata-util list-pkg-files "${MODULE_PACKAGE}" \
        > "${OUTPUT_DIR}/module-package-files.txt" || true
fi

echo
echo "Kernel module recipe build completed."
echo "Expected package: ${MODULE_PACKAGE}"
