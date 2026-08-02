#!/usr/bin/env bash

#
# Validate the Stage 10 image, packagegroup, boot-validation recipe, systemd
# services, result policy, Driver integration, and Build Directory settings.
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

exec > >(tee "${OUTPUT_DIR}/boot-validation-metadata.txt") 2>&1

IMAGE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-core/images/zale-rpi5-image.bb"
PACKAGEGROUP_PATH="${CUSTOM_LAYER_DIR}/recipes-core/packagegroups/packagegroup-zale-rpi5.bb"
RELEASE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-core/zale-image-release/zale-image-release_1.0.bb"
BOOT_RECIPE_DIR="${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation"
BOOT_RECIPE_PATH="${BOOT_RECIPE_DIR}/zale-boot-validation_1.0.bb"
BOOT_FILES_DIR="${BOOT_RECIPE_DIR}/files"
MAIN_SERVICE_PATH="${BOOT_FILES_DIR}/${BOOT_VALIDATION_SERVICE}"
FAILURE_SERVICE_PATH="${BOOT_FILES_DIR}/${BOOT_FAILURE_SERVICE}"
BOOT_SCRIPT_PATH="${BOOT_FILES_DIR}/${BOOT_VALIDATION_BINARY}"
SUMMARY_SCRIPT_PATH="${BOOT_FILES_DIR}/${BOOT_SUMMARY_BINARY}"
LIBRARY_PATH="${BOOT_FILES_DIR}/zale-validation-lib.sh"
POLICY_PATH="${BOOT_FILES_DIR}/boot-validation.conf"
TMPFILES_PATH="${BOOT_FILES_DIR}/zale-validation-tmpfiles.conf"
LOCAL_CONF="${BUILD_DIR}/conf/local.conf"

REQUIRED_FILES=(
    "${CUSTOM_LAYER_DIR}/conf/layer.conf"
    "${IMAGE_RECIPE_PATH}"
    "${PACKAGEGROUP_PATH}"
    "${RELEASE_RECIPE_PATH}"
    "${BOOT_RECIPE_PATH}"
    "${MAIN_SERVICE_PATH}"
    "${FAILURE_SERVICE_PATH}"
    "${BOOT_SCRIPT_PATH}"
    "${SUMMARY_SCRIPT_PATH}"
    "${LIBRARY_PATH}"
    "${POLICY_PATH}"
    "${TMPFILES_PATH}"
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
    pass "Custom image reuses core-image-base."
else
    fail "Custom image does not require core-image-base."
fi

if grep -Fq \
        'IMAGE_INSTALL:append = " packagegroup-zale-rpi5"' \
        "${IMAGE_RECIPE_PATH}"; then
    pass "Custom image selects packagegroup-zale-rpi5."
else
    fail "Custom image does not select packagegroup-zale-rpi5."
fi

if grep -Fq "${BOOT_VALIDATION_RECIPE}" "${PACKAGEGROUP_PATH}"; then
    pass "Validation packagegroup includes ${BOOT_VALIDATION_RECIPE}."
else
    fail "Validation packagegroup does not include ${BOOT_VALIDATION_RECIPE}."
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

if grep -Fq 'PROJECT_STAGE=10_ci_kas_configuration' "${RELEASE_RECIPE_PATH}" &&
        grep -Fq 'FEATURE_SET=rpi-button-driver,boot-validation' \
            "${RELEASE_RECIPE_PATH}"; then
    pass "Image identity recipe identifies the Stage 10 feature set."
else
    fail "Image identity recipe does not identify Stage 10 correctly."
fi

if grep -Eq '^inherit .*systemd' "${BOOT_RECIPE_PATH}" &&
        grep -Eq '^inherit .*features_check' "${BOOT_RECIPE_PATH}"; then
    pass "Boot-validation recipe inherits systemd and features_check."
else
    fail "Boot-validation recipe class inheritance is incomplete."
fi

if grep -Fq \
        'SYSTEMD_SERVICE:${PN} = "zale-boot-validation.service"' \
        "${BOOT_RECIPE_PATH}" &&
        grep -Fq 'SYSTEMD_AUTO_ENABLE:${PN} = "enable"' \
            "${BOOT_RECIPE_PATH}"; then
    pass "Only the main validation service is enabled automatically."
else
    fail "Boot-validation service enablement metadata is incorrect."
fi

if ! grep -Fq \
        'SYSTEMD_SERVICE:${PN} = "zale-boot-validation.service zale-boot-validation-failure.service"' \
        "${BOOT_RECIPE_PATH}"; then
    pass "Failure collector is not independently enabled at boot."
else
    fail "Failure collector must be started only through OnFailure=."
fi

for runtime_dependency in "rpi-button-test" "zale-image-release"; do
    if grep -Fq "${runtime_dependency}" "${BOOT_RECIPE_PATH}"; then
        pass "Boot-validation recipe depends on ${runtime_dependency}."
    else
        fail "Boot-validation recipe does not depend on ${runtime_dependency}."
    fi
done

if grep -Fq \
        'OnFailure=zale-boot-validation-failure.service' \
        "${MAIN_SERVICE_PATH}"; then
    pass "Main validation service triggers failure diagnostics."
else
    fail "Main validation service has no OnFailure collector."
fi

if grep -Fq \
        'After=systemd-modules-load.service rpi-button-validation.service' \
        "${MAIN_SERVICE_PATH}" &&
        grep -Fq 'Wants=rpi-button-validation.service' \
            "${MAIN_SERVICE_PATH}"; then
    pass "Boot validation is ordered after Driver-specific validation."
else
    fail "Boot-validation service ordering is incomplete."
fi

if grep -Fq \
        'ExecStart=/usr/libexec/zale-validation/zale-boot-validation --boot' \
        "${MAIN_SERVICE_PATH}" &&
        grep -Fq 'WantedBy=multi-user.target' "${MAIN_SERVICE_PATH}"; then
    pass "Main service executes the boot validator at multi-user boot."
else
    fail "Main boot-validation service is incomplete."
fi

if grep -Fq \
        'ExecStart=/usr/libexec/zale-validation/zale-boot-validation --collect-failure' \
        "${FAILURE_SERVICE_PATH}"; then
    pass "Failure service invokes the diagnostics collector."
else
    fail "Failure service ExecStart is incorrect."
fi

for required_mode in '--boot' '--collect-failure'; do
    if grep -Fq -- "${required_mode}" "${BOOT_SCRIPT_PATH}"; then
        pass "Boot validator implements ${required_mode}."
    else
        fail "Boot validator does not implement ${required_mode}."
    fi
done

for result_path in \
    '/var/lib/zale-validation/boot-validation.env' \
    '/var/lib/zale-validation/boot-validation.log' \
    '/var/lib/zale-validation/failure-diagnostics.txt' \
    '/run/zale-boot-validation.ready'; do

    if grep -Fq "${result_path}" "${POLICY_PATH}"; then
        pass "Validation policy defines ${result_path}."
    else
        fail "Validation policy does not define ${result_path}."
    fi
done

if grep -Fq \
        'd /var/lib/zale-validation 0755 root root -' \
        "${TMPFILES_PATH}"; then
    pass "tmpfiles rule creates the persistent validation directory."
else
    fail "tmpfiles rule is missing or incorrect."
fi

if grep -Fq 'RESULT=${result}' "${LIBRARY_PATH}" &&
        grep -Fq 'PASS_COUNT=${PASS_COUNT}' "${LIBRARY_PATH}" &&
        grep -Fq 'FAIL_COUNT=${FAIL_COUNT}' "${LIBRARY_PATH}"; then
    pass "Shared library writes machine-readable result counters."
else
    fail "Shared library result format is incomplete."
fi

if grep -Fq 'dtoverlay=rpi-button' "${LOCAL_CONF}"; then
    pass "Raspberry Pi firmware configuration enables the button overlay."
else
    fail "RPI_EXTRA_CONFIG does not enable the button overlay."
fi

if ! grep -Eq '^IMAGE_INSTALL(:|[[:space:]])' "${LOCAL_CONF}"; then
    pass "local.conf does not own the product package list."
else
    fail "Product package selection must not remain in local.conf."
fi

if ! grep -Eq '^IMAGE_BOOT_FILES(:|[[:space:]])' "${LOCAL_CONF}"; then
    pass "local.conf does not own image boot-file mapping."
else
    fail "Image boot-file mapping must remain in the image recipe."
fi

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

RECIPES=(
    "${DRIVER_RECIPE}"
    "${OVERLAY_RECIPE}"
    "${TEST_RECIPE}"
    "${IMAGE_RELEASE_RECIPE}"
    "${BOOT_VALIDATION_RECIPE}"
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

BOOT_ENV="$(mktemp)"
PACKAGEGROUP_ENV="$(mktemp)"
IMAGE_ENV="$(mktemp)"

cleanup()
{
    rm -f "${BOOT_ENV}" "${PACKAGEGROUP_ENV}" "${IMAGE_ENV}"
}

trap cleanup EXIT

bitbake -e "${BOOT_VALIDATION_RECIPE}" > "${BOOT_ENV}"
bitbake -e "${PACKAGEGROUP_RECIPE}" > "${PACKAGEGROUP_ENV}"
bitbake -e "${IMAGE_RECIPE}" > "${IMAGE_ENV}"

if grep -Eq \
        '^SYSTEMD_SERVICE="zale-boot-validation\.service"' \
        "${BOOT_ENV}"; then
    pass "Resolved SYSTEMD_SERVICE contains only the main validator."
else
    fail "Resolved SYSTEMD_SERVICE is incorrect."
fi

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

if grep -Eq \
        '^IMAGE_INSTALL="[^"]*packagegroup-zale-rpi5' \
        "${IMAGE_ENV}"; then
    pass "Resolved image includes the product packagegroup."
else
    fail "Resolved image does not include the product packagegroup."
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
