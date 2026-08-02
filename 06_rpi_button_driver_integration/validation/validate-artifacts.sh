#!/usr/bin/env bash

# Validate image, boot overlay, Driver module, test tools, and service files.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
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

IMAGE_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2")"
BMAP_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap")"
MANIFEST_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.manifest")"

if [[ -f "${IMAGE_PATH}" ]]; then
    pass "Compressed WIC image exists."
else
    fail "Compressed WIC image is missing."
fi

if [[ -f "${BMAP_PATH}" ]]; then
    pass "WIC block map exists."
else
    fail "WIC block map is missing."
fi

if [[ -f "${IMAGE_PATH}" ]] &&
        bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
    pass "Compressed WIC image passes integrity validation."
else
    fail "Compressed WIC image integrity validation failed."
fi

if [[ -f "${MANIFEST_PATH}" ]]; then
    pass "Image manifest exists."

    for package_name in "${MODULE_PACKAGE}" "${TEST_RECIPE}"; do
        if grep -Eq "^${package_name}([[:space:]]|$)" \
                "${MANIFEST_PATH}"; then
            pass "Manifest contains ${package_name}."
        else
            fail "Manifest does not contain ${package_name}."
        fi
    done
else
    fail "Image manifest is missing."
fi

DEPLOYED_OVERLAY="${DEPLOY_DIR}/${OVERLAY_FILE}"

if [[ -f "${DEPLOYED_OVERLAY}" ]]; then
    pass "Custom overlay is deployed: ${DEPLOYED_OVERLAY}"

    if command -v fdtdump >/dev/null 2>&1 &&
            fdtdump "${DEPLOYED_OVERLAY}" 2>/dev/null |
            grep -Fq 'zale,rpi-button-input'; then
        pass "Overlay contains the expected compatible string."
    else
        warn "fdtdump is unavailable or compatible-string inspection failed."
    fi
else
    fail "Custom overlay is missing from DEPLOY_DIR."
fi

BOOT_CONFIG="${DEPLOY_DIR}/bootfiles/config.txt"

if [[ -f "${BOOT_CONFIG}" ]]; then
    pass "Generated Raspberry Pi config.txt exists."

    if grep -Fqx "${OVERLAY_CONFIG_LINE}" "${BOOT_CONFIG}"; then
        pass "Generated config.txt enables rpi-button."
    else
        fail "Generated config.txt does not enable rpi-button."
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

if [[ -d "${ROOTFS_DIR}" ]]; then
    pass "Image root filesystem staging directory exists."
else
    fail "Image root filesystem staging directory is missing."
fi

if [[ -n "${ROOTFS_DIR}" ]]; then
    MODULE_PATH="$(
        find "${ROOTFS_DIR}/lib/modules" \
            -type f \
            -name "${MODULE_FILE}*" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -f "${MODULE_PATH}" ]]; then
        pass "Button kernel module is installed."
        file "${MODULE_PATH}"
    else
        fail "Button kernel module is missing."
    fi

    for binary_name in \
        "${INTERACTIVE_TEST_BINARY}" \
        "${VALIDATION_BINARY}"; do

        if [[ -x "${ROOTFS_DIR}/usr/bin/${binary_name}" ]]; then
            pass "/usr/bin/${binary_name} is installed and executable."
        else
            fail "/usr/bin/${binary_name} is missing."
        fi
    done

    AUTOLOAD_FILE="$(
        grep -RFl "${MODULE_NAME}" \
            "${ROOTFS_DIR}/etc/modules-load.d" 2>/dev/null |
            head -n 1 ||
            true
    )"

    if [[ -f "${AUTOLOAD_FILE}" ]]; then
        pass "Module autoload configuration exists."
        echo "       ${AUTOLOAD_FILE}"
    else
        fail "Module autoload configuration is missing."
    fi

    SERVICE_FILE="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/system/${VALIDATION_SERVICE}" \
            -print \
            -quit
    )"

    if [[ -f "${SERVICE_FILE}" ]]; then
        pass "Validation service unit is installed."
    else
        fail "Validation service unit is missing."
    fi

    ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -path "*/multi-user.target.wants/${VALIDATION_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -L "${ENABLE_LINK}" ]]; then
        pass "Validation service is enabled in the image."
    else
        fail "Validation service enable symlink is missing."
    fi
fi

echo
echo "Summary"
echo "PASS: ${PASS_COUNT}"
echo "WARN: ${WARN_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
