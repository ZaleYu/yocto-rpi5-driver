#!/usr/bin/env bash

# Validate the Git fetcher, pinned revision, source layout, patch, module
# integration, test package, and image package selections.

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

exec > >(tee "${OUTPUT_DIR}/git-source-metadata-validation.txt") 2>&1

RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/simple-misc-rw_git.bb"
PATCH_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files/0001-Makefile-support-Yocto-module-class.patch"
RECIPE_FILES_DIR="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files"
TEST_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-apps/simple-misc-rw-test/simple-misc-rw-test_1.0.bb"

for required_file in \
    "${CUSTOM_LAYER_DIR}/conf/layer.conf" \
    "${RECIPE_PATH}" \
    "${PATCH_PATH}" \
    "${TEST_RECIPE_PATH}"; do
    [[ -f "${required_file}" ]] &&
        pass "Required file exists: ${required_file}" ||
        fail "Required file is missing: ${required_file}"
done

if [[ ! -f "${RECIPE_FILES_DIR}/simple_misc_rw_drv.c" &&
      ! -f "${RECIPE_FILES_DIR}/Makefile" ]]; then
    pass "Driver source and upstream Makefile are not duplicated locally."
else
    fail "Driver source or upstream Makefile is incorrectly copied locally."
fi

if grep -Fq \
        'git://github.com/ZaleYu/rpi-linux-device-driver.git;protocol=https;branch=main' \
        "${RECIPE_PATH}"; then
    pass "Recipe uses the expected GitHub URL, HTTPS transport, and branch."
else
    fail "Git SRC_URI is incorrect."
fi

if grep -Eq '^SRCREV[[:space:]]*=[[:space:]]*"[0-9a-f]{40}"' \
        "${RECIPE_PATH}"; then
    pass "Recipe pins a full 40-character SRCREV."
else
    fail "Recipe does not pin a full commit ID."
fi

if grep -Fq "${DRIVER_GIT_SRCREV}" "${RECIPE_PATH}"; then
    pass "Recipe SRCREV matches environment.conf."
else
    fail "Recipe SRCREV and environment.conf disagree."
fi

if ! grep -Fq 'AUTOREV' "${RECIPE_PATH}"; then
    pass "Recipe does not use AUTOREV."
else
    fail "AUTOREV is not allowed in this reproducible example."
fi

if grep -Fq 'S = "${WORKDIR}/git/simple_misc_rw"' "${RECIPE_PATH}"; then
    pass "S selects the simple_misc_rw subdirectory."
else
    fail "S does not select the expected Driver subdirectory."
fi

if grep -Fq \
        'file://0001-Makefile-support-Yocto-module-class.patch' \
        "${RECIPE_PATH}"; then
    pass "Recipe includes the integration patch."
else
    fail "Integration patch is missing from SRC_URI."
fi

if grep -Eq '^inherit[[:space:]]+module([[:space:]]|$)' \
        "${RECIPE_PATH}"; then
    pass "Module recipe inherits module."
else
    fail "Module recipe does not inherit module."
fi

if grep -Eq '^KERNEL_MODULE_AUTOLOAD.*simple_misc_rw_drv' \
        "${RECIPE_PATH}"; then
    pass "Module autoload is configured."
else
    fail "Module autoload is not configured."
fi

if grep -Fq 'kernel-module-simple-misc-rw-drv' "${TEST_RECIPE_PATH}"; then
    pass "Test package depends on the generated module package."
else
    fail "Test package runtime dependency is incorrect."
fi

if grep -Fq "${MODULE_PACKAGE}" "${BUILD_DIR}/conf/local.conf" &&
        grep -Fq "${TEST_RECIPE}" "${BUILD_DIR}/conf/local.conf"; then
    pass "Image configuration contains both packages."
else
    fail "Image package selections are incomplete."
fi

source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

for recipe in "${MODULE_RECIPE}" "${TEST_RECIPE}"; do
    if bitbake-layers show-recipes "${recipe}" | grep -Fq "${recipe}"; then
        pass "BitBake discovers ${recipe}."
    else
        fail "BitBake does not discover ${recipe}."
    fi
done

MODULE_ENV="$(mktemp)"
trap 'rm -f "${MODULE_ENV}"' EXIT

if bitbake -e "${MODULE_RECIPE}" > "${MODULE_ENV}"; then
    pass "Module recipe metadata parses."
else
    fail "Module recipe metadata parsing failed."
fi

if grep -Eq "^SRCREV=\"${DRIVER_GIT_SRCREV}\"" "${MODULE_ENV}"; then
    pass "Resolved SRCREV matches the pinned commit."
else
    fail "Resolved SRCREV does not match the pinned commit."
fi

if grep -Eq '^S="[^\"]*/git/simple_misc_rw"' "${MODULE_ENV}"; then
    pass "Resolved S points to simple_misc_rw."
else
    fail "Resolved S is incorrect."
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
