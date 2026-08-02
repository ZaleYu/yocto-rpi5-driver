#!/usr/bin/env bash

#
# Validate the custom image recipe, packagegroup, image identity package,
# Driver/overlay/test recipes, and Build Directory configuration.
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=../environment.conf
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ||
      ! -f "${BUILD_DIR}/conf/bblayers.conf" ]]; then
    echo "ERROR: Run ./setup-workspace.sh first." >&2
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

exec > >(tee "${OUTPUT_DIR}/image-metadata-validation.txt") 2>&1

IMAGE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-core/images/zale-rpi5-image.bb"
PACKAGEGROUP_PATH="${CUSTOM_LAYER_DIR}/recipes-core/packagegroups/packagegroup-zale-rpi5.bb"
RELEASE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-core/zale-image-release/zale-image-release_1.0.bb"
DRIVER_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/rpi-button-input/rpi-button-input_git.bb"
OVERLAY_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-bsp/rpi-button-overlay/rpi-button-overlay_git.bb"
TEST_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-test/rpi-button-test/rpi-button-test_1.0.bb"
LOCAL_CONF="${BUILD_DIR}/conf/local.conf"

REQUIRED_FILES=(
    "${CUSTOM_LAYER_DIR}/conf/layer.conf"
    "${IMAGE_RECIPE_PATH}"
    "${PACKAGEGROUP_PATH}"
    "${RELEASE_RECIPE_PATH}"
    "${DRIVER_RECIPE_PATH}"
    "${OVERLAY_RECIPE_PATH}"
    "${TEST_RECIPE_PATH}"
)

for required_file in "${REQUIRED_FILES[@]}"; do
    if [[ -f "${required_file}" ]]; then
        pass "Required file exists: ${required_file}"
    else
        fail "Required file is missing: ${required_file}"
    fi
done

if grep -Fq \
        'require recipes-core/images/core-image-base.bb' \
        "${IMAGE_RECIPE_PATH}"; then
    pass "Custom image reuses the proven core-image-base definition."
else
    fail "Custom image does not require core-image-base."
fi

if grep -Fq \
        'IMAGE_INSTALL:append = " packagegroup-zale-rpi5"' \
        "${IMAGE_RECIPE_PATH}"; then
    pass "Custom image selects the product packagegroup."
else
    fail "Custom image does not select packagegroup-zale-rpi5."
fi

if grep -Fq \
        'do_image_wic[depends] += "rpi-button-overlay:do_deploy"' \
        "${IMAGE_RECIPE_PATH}"; then
    pass "Custom image waits for overlay deployment."
else
    fail "Custom image does not depend on overlay deployment."
fi

if grep -Fq \
        'IMAGE_BOOT_FILES:append = " rpi-button.dtbo;overlays/rpi-button.dtbo"' \
        "${IMAGE_RECIPE_PATH}"; then
    pass "Custom image maps the overlay into the FAT boot partition."
else
    fail "Custom image boot-file mapping is missing."
fi

if grep -Fq 'inherit packagegroup' "${PACKAGEGROUP_PATH}"; then
    pass "Product packagegroup inherits packagegroup."
else
    fail "Product packagegroup does not inherit packagegroup."
fi

PACKAGE_ARCH_LINE="$(
    grep -n '^PACKAGE_ARCH[[:space:]]*=' "${PACKAGEGROUP_PATH}" |
        head -n 1 |
        cut -d: -f1 || true
)"

INHERIT_LINE="$(
    grep -n '^inherit[[:space:]]\+packagegroup' "${PACKAGEGROUP_PATH}" |
        head -n 1 |
        cut -d: -f1 || true
)"

if [[ -n "${PACKAGE_ARCH_LINE}" &&
      -n "${INHERIT_LINE}" &&
      "${PACKAGE_ARCH_LINE}" -lt "${INHERIT_LINE}" ]]; then
    pass "PACKAGE_ARCH is set before inherit packagegroup."
else
    fail "PACKAGE_ARCH must be set before inherit packagegroup."
fi

for package_name in \
    "kernel-module-rpi-button-input" \
    "rpi-button-test" \
    "zale-image-release"; do

    if grep -Fq "${package_name}" "${PACKAGEGROUP_PATH}"; then
        pass "Packagegroup references ${package_name}."
    else
        fail "Packagegroup does not reference ${package_name}."
    fi
done

if grep -Fq 'packagegroup-zale-rpi5-runtime' <(
        sed 's/${PN}/packagegroup-zale-rpi5/g' "${PACKAGEGROUP_PATH}"
    ) &&
        grep -Fq 'packagegroup-zale-rpi5-validation' <(
            sed 's/${PN}/packagegroup-zale-rpi5/g' "${PACKAGEGROUP_PATH}"
        ); then
    pass "Packagegroup is divided into runtime and validation groups."
else
    fail "Packagegroup functional subgroups are incomplete."
fi

if grep -Fq 'IMAGE_NAME=zale-rpi5-image' "${RELEASE_RECIPE_PATH}" &&
        grep -Fq 'PROJECT_STAGE=07_custom_rpi5_image' \
            "${RELEASE_RECIPE_PATH}"; then
    pass "Image identity recipe installs the expected product metadata."
else
    fail "Image identity recipe content is incomplete."
fi

if grep -Eq '^MACHINE[[:space:]]*=[[:space:]]*"raspberrypi5"' \
        "${LOCAL_CONF}"; then
    pass "Build configuration selects Raspberry Pi 5."
else
    fail "Build configuration does not select Raspberry Pi 5."
fi

if grep -Eq '^INIT_MANAGER[[:space:]]*=[[:space:]]*"systemd"' \
        "${LOCAL_CONF}"; then
    pass "Build configuration selects systemd."
else
    fail "Build configuration does not select systemd."
fi

if grep -Fq 'dtoverlay=rpi-button' "${LOCAL_CONF}"; then
    pass "Global Raspberry Pi configuration enables the button overlay."
else
    fail "RPI_EXTRA_CONFIG does not enable the button overlay."
fi

if ! grep -Eq '^IMAGE_INSTALL(:|[[:space:]])' "${LOCAL_CONF}"; then
    pass "local.conf no longer owns the product package list."
else
    fail "Product package selection must not remain in local.conf."
fi

if ! grep -Eq '^IMAGE_BOOT_FILES(:|[[:space:]])' "${LOCAL_CONF}"; then
    pass "local.conf no longer owns the custom image boot-file mapping."
else
    fail "Overlay boot-file mapping must be owned by the custom image recipe."
fi

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

RECIPES=(
    "${DRIVER_RECIPE}"
    "${OVERLAY_RECIPE}"
    "${TEST_RECIPE}"
    "${IMAGE_RELEASE_RECIPE}"
    "${PACKAGEGROUP_RECIPE}"
    "${IMAGE_RECIPE}"
)

for recipe in "${RECIPES[@]}"; do
    if bitbake-layers show-recipes "${recipe}" |
            grep -Fq "${recipe}"; then
        pass "BitBake discovers ${recipe}."
    else
        fail "BitBake does not discover ${recipe}."
    fi

    if bitbake -e "${recipe}" >/dev/null; then
        pass "${recipe} metadata parses."
    else
        fail "${recipe} metadata parsing failed."
    fi
done

PACKAGEGROUP_ENV="$(mktemp)"
IMAGE_ENV="$(mktemp)"

cleanup()
{
    rm -f "${PACKAGEGROUP_ENV}" "${IMAGE_ENV}"
}

trap cleanup EXIT

bitbake -e "${PACKAGEGROUP_RECIPE}" > "${PACKAGEGROUP_ENV}"
bitbake -e "${IMAGE_RECIPE}" > "${IMAGE_ENV}"

RESOLVED_PACKAGE_ARCH="$(
    sed -n 's/^PACKAGE_ARCH="\([^"]*\)"/\1/p' "${PACKAGEGROUP_ENV}" |
        tail -n 1
)"

if [[ -n "${RESOLVED_PACKAGE_ARCH}" &&
      "${RESOLVED_PACKAGE_ARCH}" != "all" ]]; then
    pass "Resolved packagegroup architecture is machine-specific: ${RESOLVED_PACKAGE_ARCH}."
else
    fail "Resolved packagegroup architecture must not be allarch."
fi

if grep -Eq '^IMAGE_INSTALL="[^"].*packagegroup-zale-rpi5' \
        "${IMAGE_ENV}"; then
    pass "Resolved custom image includes packagegroup-zale-rpi5."
else
    fail "Resolved custom image does not include the product packagegroup."
fi

if grep -Eq '^IMAGE_BOOT_FILES="[^"].*rpi-button\.dtbo;overlays/rpi-button\.dtbo' \
        "${IMAGE_ENV}"; then
    pass "Resolved custom image contains the overlay boot-file mapping."
else
    fail "Resolved custom image does not contain the overlay boot-file mapping."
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
