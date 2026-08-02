#!/usr/bin/env bash

# Validate Driver, overlay, test, systemd, and Raspberry Pi boot metadata.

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

exec > >(tee "${OUTPUT_DIR}/integration-metadata-validation.txt") 2>&1

DRIVER_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/rpi-button-input/rpi-button-input_git.bb"
OVERLAY_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-bsp/rpi-button-overlay/rpi-button-overlay_git.bb"
TEST_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-test/rpi-button-test/rpi-button-test_1.0.bb"
SERVICE_PATH="${CUSTOM_LAYER_DIR}/recipes-test/rpi-button-test/files/${VALIDATION_SERVICE}"

REQUIRED_FILES=(
    "${CUSTOM_LAYER_DIR}/conf/layer.conf"
    "${DRIVER_RECIPE_PATH}"
    "${OVERLAY_RECIPE_PATH}"
    "${TEST_RECIPE_PATH}"
    "${SERVICE_PATH}"
)

for required_file in "${REQUIRED_FILES[@]}"; do
    if [[ -f "${required_file}" ]]; then
        pass "Required file exists: ${required_file}"
    else
        fail "Required file is missing: ${required_file}"
    fi
done

for recipe_path in "${DRIVER_RECIPE_PATH}" "${OVERLAY_RECIPE_PATH}"; do
    if grep -Fq "${DRIVER_GIT_SRCREV}" "${recipe_path}"; then
        pass "$(basename "${recipe_path}") pins the expected Driver commit."
    else
        fail "$(basename "${recipe_path}") has an unexpected SRCREV."
    fi

    if ! grep -Fq 'AUTOREV' "${recipe_path}"; then
        pass "$(basename "${recipe_path}") does not use AUTOREV."
    else
        fail "$(basename "${recipe_path}") must not use AUTOREV."
    fi
done

if grep -Eq '^inherit[[:space:]]+module([[:space:]]|$)' \
        "${DRIVER_RECIPE_PATH}"; then
    pass "Driver recipe inherits module."
else
    fail "Driver recipe does not inherit module."
fi

if grep -Fq 'KERNEL_MODULE_AUTOLOAD += "rpi_button_input"' \
        "${DRIVER_RECIPE_PATH}"; then
    pass "Driver recipe enables module autoload."
else
    fail "Driver module autoload is not configured."
fi

if grep -Fq \
        '0002-platform-driver-use-remove-new-for-linux-6.6.patch' \
        "${DRIVER_RECIPE_PATH}"; then
    pass "Driver recipe includes the Linux 6.6 callback patch."
else
    fail "Linux 6.6 callback patch is missing."
fi

if grep -Eq '^inherit[[:space:]]+deploy[[:space:]]+nopackages' \
        "${OVERLAY_RECIPE_PATH}"; then
    pass "Overlay recipe inherits deploy and nopackages."
else
    fail "Overlay recipe class inheritance is incorrect."
fi

if grep -Fq 'DEPENDS = "dtc-native"' "${OVERLAY_RECIPE_PATH}" &&
        grep -Fq 'dtc"' "${OVERLAY_RECIPE_PATH}"; then
    pass "Overlay recipe uses the native Device Tree compiler."
else
    fail "Overlay recipe does not use dtc-native correctly."
fi

if grep -Fq 'rpi-button.dtbo' "${OVERLAY_RECIPE_PATH}"; then
    pass "Overlay recipe produces rpi-button.dtbo."
else
    fail "Overlay output name is incorrect."
fi

if grep -Fq "${MODULE_PACKAGE}" "${BUILD_DIR}/conf/local.conf" &&
        grep -Fq "${TEST_RECIPE}" "${BUILD_DIR}/conf/local.conf"; then
    pass "Image configuration installs Driver and test packages."
else
    fail "Image package selections are incomplete."
fi

if grep -Fq \
        'rpi-button.dtbo;overlays/rpi-button.dtbo' \
        "${BUILD_DIR}/conf/local.conf"; then
    pass "IMAGE_BOOT_FILES maps the custom overlay into the boot partition."
else
    fail "Custom overlay boot-file mapping is missing."
fi

if grep -Fq 'rpi-button-overlay:do_deploy' \
        "${BUILD_DIR}/conf/local.conf"; then
    pass "WIC image depends on overlay deployment."
else
    fail "WIC dependency on overlay deployment is missing."
fi

if grep -Fq 'dtoverlay=rpi-button' "${BUILD_DIR}/conf/local.conf"; then
    pass "RPI_EXTRA_CONFIG enables the custom overlay."
else
    fail "Raspberry Pi overlay enable line is missing."
fi

if grep -Eq '^inherit .*systemd' "${TEST_RECIPE_PATH}" &&
        grep -Fq \
            'SYSTEMD_SERVICE:${PN} = "rpi-button-validation.service"' \
            "${TEST_RECIPE_PATH}" &&
        grep -Fq 'SYSTEMD_AUTO_ENABLE = "enable"' \
            "${TEST_RECIPE_PATH}"; then
    pass "Test recipe installs and enables the validation service."
else
    fail "Validation service metadata is incomplete."
fi

if grep -Fq \
        'ExecStart=/usr/bin/rpi-button-validate --timeout 10' \
        "${SERVICE_PATH}"; then
    pass "Boot service performs non-interactive validation."
else
    fail "Boot service ExecStart is incorrect."
fi

if ! grep -Fq 'rpi-button-test' "${SERVICE_PATH}"; then
    pass "Boot service does not wait for physical button events."
else
    fail "Boot service must not run the interactive test."
fi

source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

for recipe in \
    "${DRIVER_RECIPE}" \
    "${OVERLAY_RECIPE}" \
    "${TEST_RECIPE}"; do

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

IMAGE_ENV="$(mktemp)"
trap 'rm -f "${IMAGE_ENV}"' EXIT

bitbake -e "${IMAGE_RECIPE}" > "${IMAGE_ENV}"

if grep -Eq '^INIT_MANAGER="systemd"' "${IMAGE_ENV}"; then
    pass "Image uses systemd."
else
    fail "Image does not use systemd."
fi

if grep -Eq '^IMAGE_BOOT_FILES="[^"]*rpi-button\.dtbo;overlays/rpi-button\.dtbo' \
        "${IMAGE_ENV}"; then
    pass "Resolved IMAGE_BOOT_FILES contains the custom overlay."
else
    fail "Resolved IMAGE_BOOT_FILES does not contain the custom overlay."
fi

echo
echo "Summary"
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
