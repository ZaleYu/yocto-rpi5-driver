#!/usr/bin/env bash

#
# Validate the custom layer and zale-hello recipe metadata.
#
# Usage:
#
#   ./validation/validate-layer.sh
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=../environment.conf
source "${CONFIG_FILE}"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ]]; then
    echo "ERROR: Poky source tree is missing." >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

if [[ ! -f "${BUILD_DIR}/conf/bblayers.conf" ]]; then
    echo "ERROR: Build configuration is missing." >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"

PASS_COUNT=0
FAIL_COUNT=0

pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))
    echo "[PASS] $1"
}

fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))
    echo "[FAIL] $1"
}

REPORT_FILE="${OUTPUT_DIR}/layer-validation.txt"
exec > >(tee "${REPORT_FILE}") 2>&1

echo "Custom Yocto Layer Validation"
echo "============================="
echo

if [[ -d "${CUSTOM_LAYER_DIR}" ]]; then
    pass "Custom layer directory exists."
else
    fail "Custom layer directory is missing."
fi

if [[ -f "${CUSTOM_LAYER_DIR}/conf/layer.conf" ]]; then
    pass "layer.conf exists."
else
    fail "layer.conf is missing."
fi

if grep -Eq \
        'LAYERSERIES_COMPAT_zale-rpi5[[:space:]]*=[[:space:]]*"scarthgap"' \
        "${CUSTOM_LAYER_DIR}/conf/layer.conf"; then
    pass "Layer declares Scarthgap compatibility."
else
    fail "Layer does not declare Scarthgap compatibility."
fi

RECIPE_PATH="$(
    find "${CUSTOM_LAYER_DIR}" \
        -type f \
        -name "${APPLICATION_RECIPE}_*.bb" \
        -print \
        -quit
)"

if [[ -n "${RECIPE_PATH}" ]]; then
    pass "Application recipe exists: ${RECIPE_PATH}"
else
    fail "Application recipe file was not found."
fi

SOURCE_PATH="$(
    find "${CUSTOM_LAYER_DIR}" \
        -type f \
        -name "${APPLICATION_BINARY}.c" \
        -print \
        -quit
)"

if [[ -n "${SOURCE_PATH}" ]]; then
    pass "Application source exists: ${SOURCE_PATH}"
else
    fail "Application source file was not found."
fi

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

LAYERS_OUTPUT="$(bitbake-layers show-layers)"
echo
echo "${LAYERS_OUTPUT}"
echo

if grep -Fq "${CUSTOM_LAYER_DIR}" <<< "${LAYERS_OUTPUT}"; then
    pass "BitBake configuration includes the custom layer."
else
    fail "BitBake configuration does not include the custom layer."
fi

RECIPES_OUTPUT="$(bitbake-layers show-recipes "${APPLICATION_RECIPE}")"
echo
echo "${RECIPES_OUTPUT}"
echo

if grep -Fq "${APPLICATION_RECIPE}" <<< "${RECIPES_OUTPUT}"; then
    pass "BitBake discovers the application recipe."
else
    fail "BitBake does not discover the application recipe."
fi

if bitbake -e "${APPLICATION_RECIPE}" >/dev/null; then
    pass "Recipe metadata parses successfully."
else
    fail "Recipe metadata parsing failed."
fi

echo
echo "Summary"
echo "-------"
echo
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo
    echo "Result: FAIL"
    exit 1
fi

echo
echo "Result: PASS"
exit 0
