#!/usr/bin/env bash

#
# Validate the Stage 9 image, package manifest, validation framework files,
# service enablement, Driver module, overlay, and boot configuration.
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=../environment.conf
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))
    echo "[PASS] $1"
}

warn()
{
    WARN_COUNT=$((WARN_COUNT + 1))
    echo "[WARN] $1"
}

fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))
    echo "[FAIL] $1"
}

latest_match()
{
    find -L "${DEPLOY_DIR}" \
        -maxdepth 1 \
        -type f \
        -name "$1" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr |
        head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
}

mkdir -p "${OUTPUT_DIR}"
exec > >(tee "${OUTPUT_DIR}/artifact-validation.txt") 2>&1

echo "Stage 9 Manual CI Image Artifact Check"
echo "============================================"
echo

if [[ -d "${DEPLOY_DIR}" ]]; then
    pass "Deploy directory exists."
else
    fail "Deploy directory does not exist."
fi

IMAGE_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2")"
BMAP_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap")"
MANIFEST_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.manifest")"

if [[ -n "${IMAGE_PATH}" && -f "${IMAGE_PATH}" ]]; then
    pass "Compressed custom WIC image exists: $(basename "${IMAGE_PATH}")"

    if command -v bzip2 >/dev/null 2>&1 &&
            bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
        pass "Compressed WIC image passes integrity validation."
    else
        fail "Compressed WIC image integrity validation failed."
    fi
else
    fail "Compressed custom WIC image is missing."
fi

if [[ -n "${BMAP_PATH}" && -f "${BMAP_PATH}" ]]; then
    pass "Custom WIC block map exists."
else
    fail "Custom WIC block map is missing."
fi

if [[ -n "${MANIFEST_PATH}" && -f "${MANIFEST_PATH}" ]]; then
    pass "Custom image package manifest exists."

    REQUIRED_PACKAGES=(
        "${PACKAGEGROUP_RECIPE}"
        "${PACKAGEGROUP_RECIPE}-runtime"
        "${PACKAGEGROUP_RECIPE}-validation"
        "${IMAGE_RELEASE_RECIPE}"
        "${BOOT_VALIDATION_RECIPE}"
        "${MODULE_PACKAGE}"
        "${TEST_RECIPE}"
    )

    for package_name in "${REQUIRED_PACKAGES[@]}"; do
        if grep -Eq "^${package_name}([[:space:]]|$)" \
                "${MANIFEST_PATH}"; then
            pass "Manifest contains ${package_name}."
        else
            fail "Manifest does not contain ${package_name}."
        fi
    done
else
    fail "Custom image package manifest is missing."
fi

DEPLOYED_OVERLAY="${DEPLOY_DIR}/${OVERLAY_FILE}"

if [[ -f "${DEPLOYED_OVERLAY}" ]]; then
    pass "Custom Device Tree overlay is deployed."

    if command -v fdtdump >/dev/null 2>&1; then
        if fdtdump "${DEPLOYED_OVERLAY}" 2>/dev/null |
                grep -Fq 'zale,rpi-button-input'; then
            pass "Overlay contains the expected compatible string."
        else
            fail "Overlay compatible string is missing."
        fi
    else
        warn "fdtdump is unavailable; overlay content was not decoded."
    fi
else
    fail "Custom Device Tree overlay is missing."
fi

BOOT_CONFIG="${DEPLOY_DIR}/bootfiles/config.txt"

if [[ -f "${BOOT_CONFIG}" ]]; then
    pass "Generated Raspberry Pi config.txt exists."

    if grep -Fqx "${OVERLAY_CONFIG_LINE}" "${BOOT_CONFIG}"; then
        pass "Generated config.txt enables ${OVERLAY_NAME}."
    else
        fail "Generated config.txt does not enable ${OVERLAY_NAME}."
    fi
else
    fail "Generated Raspberry Pi config.txt is missing."
fi

ROOTFS_DIR="$(
    find "${BUILD_DIR}/tmp/work" \
        -type d \
        -path "*/${IMAGE_RECIPE}/*/rootfs" \
        -print 2>/dev/null |
        sort |
        tail -n 1
)"

if [[ -n "${ROOTFS_DIR}" && -d "${ROOTFS_DIR}" ]]; then
    pass "Custom image root filesystem staging directory exists."
else
    fail "Custom image root filesystem staging directory is missing."
fi

if [[ -n "${ROOTFS_DIR}" && -d "${ROOTFS_DIR}" ]]; then
    RELEASE_PATH="${ROOTFS_DIR}${IMAGE_RELEASE_FILE}"

    if [[ -f "${RELEASE_PATH}" ]] &&
            grep -Fqx 'PROJECT_STAGE=09_ci_manual_configuration' "${RELEASE_PATH}"; then
        pass "Image identity identifies Stage 9."
    else
        fail "Stage 9 image identity is missing or incorrect."
    fi

    MODULE_PATH="$(
        find "${ROOTFS_DIR}/lib/modules" \
            -type f \
            -name "${MODULE_FILE}*" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${MODULE_PATH}" && -f "${MODULE_PATH}" ]]; then
        pass "Button kernel module is installed."
    else
        fail "Button kernel module is missing."
    fi

    REQUIRED_EXECUTABLES=(
        "/usr/bin/${INTERACTIVE_TEST_BINARY}"
        "/usr/bin/${VALIDATION_BINARY}"
        "/usr/bin/${BOOT_SUMMARY_BINARY}"
        "/usr/libexec/zale-validation/${BOOT_VALIDATION_BINARY}"
    )

    for executable_path in "${REQUIRED_EXECUTABLES[@]}"; do
        if [[ -x "${ROOTFS_DIR}${executable_path}" ]]; then
            pass "${executable_path} is installed and executable."
        else
            fail "${executable_path} is missing or not executable."
        fi
    done

    REQUIRED_FILES=(
        "${BOOT_VALIDATION_CONFIG}"
        "/usr/libexec/zale-validation/zale-validation-lib.sh"
        "/usr/lib/tmpfiles.d/zale-validation.conf"
    )

    for file_path in "${REQUIRED_FILES[@]}"; do
        if [[ -f "${ROOTFS_DIR}${file_path}" ]]; then
            pass "${file_path} is installed."
        else
            fail "${file_path} is missing."
        fi
    done

    MAIN_SERVICE_FILE="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/system/${BOOT_VALIDATION_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    FAILURE_SERVICE_FILE="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/system/${BOOT_FAILURE_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -f "${MAIN_SERVICE_FILE}" ]]; then
        pass "Main boot-validation service is installed."
    else
        fail "Main boot-validation service is missing."
    fi

    if [[ -f "${FAILURE_SERVICE_FILE}" ]]; then
        pass "Failure diagnostics service is installed."
    else
        fail "Failure diagnostics service is missing."
    fi

    MAIN_ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -path "*/multi-user.target.wants/${BOOT_VALIDATION_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -L "${MAIN_ENABLE_LINK}" ]]; then
        pass "Main boot-validation service is enabled."
    else
        fail "Main boot-validation service enable symlink is missing."
    fi

    FAILURE_ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -name "${BOOT_FAILURE_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -z "${FAILURE_ENABLE_LINK}" ]]; then
        pass "Failure collector is not independently enabled."
    else
        fail "Failure collector must not be independently enabled."
    fi

    if [[ ! -e "${ROOTFS_DIR}${BOOT_VALIDATION_RESULT_FILE}" &&
          ! -e "${ROOTFS_DIR}${BOOT_READY_MARKER}" ]]; then
        pass "Runtime result and ready marker are not pre-created in the image."
    else
        fail "Runtime validation output must not be embedded in the static image."
    fi
fi

echo
echo "Summary"
echo "-------"
echo "PASS: ${PASS_COUNT}"
echo "WARN: ${WARN_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
