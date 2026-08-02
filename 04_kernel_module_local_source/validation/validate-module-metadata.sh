#!/usr/bin/env bash

# Validate the local module recipe, test recipe, and image configuration.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ]]; then
    echo "ERROR: Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
PASS_COUNT=0
FAIL_COUNT=0

pass() { PASS_COUNT=$((PASS_COUNT + 1)); echo "[PASS] $1"; }
fail() { FAIL_COUNT=$((FAIL_COUNT + 1)); echo "[FAIL] $1"; }

REPORT_FILE="${OUTPUT_DIR}/module-metadata-validation.txt"
exec > >(tee "${REPORT_FILE}") 2>&1

MODULE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/simple-misc-rw_1.0.bb"
MODULE_SOURCE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files/simple_misc_rw_drv.c"
MODULE_MAKEFILE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files/Makefile"
TEST_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-apps/simple-misc-rw-test/simple-misc-rw-test_1.0.bb"
TEST_SOURCE_PATH="${CUSTOM_LAYER_DIR}/recipes-apps/simple-misc-rw-test/files/simple_misc_rw_test.c"

for required_file in \
    "${CUSTOM_LAYER_DIR}/conf/layer.conf" \
    "${MODULE_RECIPE_PATH}" \
    "${MODULE_SOURCE_PATH}" \
    "${MODULE_MAKEFILE_PATH}" \
    "${TEST_RECIPE_PATH}" \
    "${TEST_SOURCE_PATH}"; do
    if [[ -f "${required_file}" ]]; then
        pass "Required file exists: ${required_file}"
    else
        fail "Required file is missing: ${required_file}"
    fi
done

if grep -Eq '^inherit[[:space:]]+module([[:space:]]|$)' \
        "${MODULE_RECIPE_PATH}"; then
    pass "Module recipe inherits module."
else
    fail "Module recipe does not inherit module."
fi

if grep -Eq \
        '^KERNEL_MODULE_AUTOLOAD.*simple_misc_rw_drv' \
        "${MODULE_RECIPE_PATH}"; then
    pass "Module recipe configures boot-time autoload."
else
    fail "KERNEL_MODULE_AUTOLOAD is missing or incorrect."
fi

if grep -Eq '^obj-m[[:space:]]*:=[[:space:]]*simple_misc_rw_drv\.o' \
        "${MODULE_MAKEFILE_PATH}"; then
    pass "Makefile builds simple_misc_rw_drv.ko."
else
    fail "Makefile obj-m setting is incorrect."
fi

if grep -Fq 'KERNEL_SRC' "${MODULE_MAKEFILE_PATH}"; then
    pass "Makefile accepts the Yocto target kernel source path."
else
    fail "Makefile does not use KERNEL_SRC."
fi

if grep -Eq \
        'RDEPENDS:\$\{PN\}.*kernel-module-simple-misc-rw-drv' \
        "${TEST_RECIPE_PATH}"; then
    pass "Test package depends on the generated module package."
else
    fail "Test package runtime dependency is missing or incorrect."
fi

if grep -Fq "${MODULE_PACKAGE}" "${BUILD_DIR}/conf/local.conf" &&
        grep -Fq "${TEST_RECIPE}" "${BUILD_DIR}/conf/local.conf"; then
    pass "Image configuration installs the module and test packages."
else
    fail "Image package selections are incomplete."
fi

source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

LAYERS_OUTPUT="$(bitbake-layers show-layers)"
if grep -Fq "${CUSTOM_LAYER_DIR}" <<< "${LAYERS_OUTPUT}"; then
    pass "BitBake includes the custom layer."
else
    fail "BitBake does not include the custom layer."
fi

for recipe in "${MODULE_RECIPE}" "${TEST_RECIPE}"; do
    if bitbake-layers show-recipes "${recipe}" |
            grep -Fq "${recipe}"; then
        pass "BitBake discovers ${recipe}."
    else
        fail "BitBake does not discover ${recipe}."
    fi

done

MODULE_ENV="$(mktemp)"
TEST_ENV="$(mktemp)"
trap 'rm -f "${MODULE_ENV}" "${TEST_ENV}"' EXIT

if bitbake -e "${MODULE_RECIPE}" > "${MODULE_ENV}"; then
    pass "Module recipe metadata parses."
else
    fail "Module recipe metadata parsing failed."
fi

if bitbake -e "${TEST_RECIPE}" > "${TEST_ENV}"; then
    pass "Test recipe metadata parses."
else
    fail "Test recipe metadata parsing failed."
fi

if grep -Eq '^KERNEL_MODULE_AUTOLOAD="[^"]*simple_misc_rw_drv' \
        "${MODULE_ENV}"; then
    pass "Resolved KERNEL_MODULE_AUTOLOAD contains the module."
else
    fail "Resolved KERNEL_MODULE_AUTOLOAD is incorrect."
fi

if grep -Eq \
        '^RDEPENDS:simple-misc-rw-test="[^"]*kernel-module-simple-misc-rw-drv' \
        "${TEST_ENV}" ||
        grep -Eq \
        '^RDEPENDS="[^"]*kernel-module-simple-misc-rw-drv' \
        "${TEST_ENV}"; then
    pass "Resolved test package dependency contains the module package."
else
    fail "Resolved test package dependency is incorrect."
fi

echo
echo "Summary"
echo "-------"
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
