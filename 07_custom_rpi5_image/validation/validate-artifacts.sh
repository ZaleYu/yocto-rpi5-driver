#!/usr/bin/env bash

#
# Validate the custom image, package manifest, image identity, Driver module,
# test tools, validation service, Device Tree overlay, and boot configuration.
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

echo "Custom Raspberry Pi 5 Image Validation"
echo "======================================"
echo
echo "Image recipe:    ${IMAGE_RECIPE}"
echo "Deploy directory: ${DEPLOY_DIR}"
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
    pass "Custom compressed WIC image exists: $(basename "${IMAGE_PATH}")"

    if command -v bzip2 >/dev/null 2>&1 &&
            bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
        pass "Compressed WIC image passes the bzip2 integrity check."
    else
        fail "Compressed WIC image integrity validation failed."
    fi
else
    fail "Custom compressed WIC image is missing."
fi

if [[ -n "${BMAP_PATH}" && -f "${BMAP_PATH}" ]]; then
    pass "Custom WIC block map exists: $(basename "${BMAP_PATH}")"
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
    echo "       ${DEPLOYED_OVERLAY}"

    if command -v fdtdump >/dev/null 2>&1; then
        if fdtdump "${DEPLOYED_OVERLAY}" 2>/dev/null |
                grep -Fq 'zale,rpi-button-input'; then
            pass "Overlay contains the expected compatible string."
        else
            fail "Overlay compatible string is missing or incorrect."
        fi
    else
        warn "fdtdump is unavailable; overlay content was not decoded."
    fi
else
    fail "Custom Device Tree overlay is missing from DEPLOY_DIR."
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
    echo "       ${ROOTFS_DIR}"
else
    fail "Custom image root filesystem staging directory is missing."
fi

if [[ -n "${ROOTFS_DIR}" && -d "${ROOTFS_DIR}" ]]; then
    RELEASE_PATH="${ROOTFS_DIR}${IMAGE_RELEASE_FILE}"

    if [[ -f "${RELEASE_PATH}" ]]; then
        pass "Custom image identity file exists."
        echo
        echo "Image identity:"
        cat "${RELEASE_PATH}"

        if grep -Fqx 'IMAGE_NAME=zale-rpi5-image' "${RELEASE_PATH}" &&
                grep -Fqx 'PROJECT_STAGE=07_custom_rpi5_image' \
                    "${RELEASE_PATH}" &&
                grep -Fqx 'TARGET_MACHINE=raspberrypi5' \
                    "${RELEASE_PATH}" &&
                grep -Fqx 'PACKAGEGROUP=packagegroup-zale-rpi5' \
                    "${RELEASE_PATH}"; then
            pass "Custom image identity content is valid."
        else
            fail "Custom image identity content is incomplete."
        fi
    else
        fail "Custom image identity file is missing."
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
        file "${MODULE_PATH}"
    else
        fail "Button kernel module is missing from the custom image."
    fi

    for binary_name in \
        "${INTERACTIVE_TEST_BINARY}" \
        "${VALIDATION_BINARY}"; do

        BINARY_PATH="${ROOTFS_DIR}/usr/bin/${binary_name}"

        if [[ -x "${BINARY_PATH}" ]]; then
            pass "/usr/bin/${binary_name} is installed and executable."
        else
            fail "/usr/bin/${binary_name} is missing or not executable."
        fi
    done

    AUTOLOAD_FILE="$(
        grep -RFl "${MODULE_NAME}" \
            "${ROOTFS_DIR}/etc/modules-load.d" 2>/dev/null |
            head -n 1 || true
    )"

    if [[ -n "${AUTOLOAD_FILE}" && -f "${AUTOLOAD_FILE}" ]]; then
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
            -quit 2>/dev/null
    )"

    if [[ -n "${SERVICE_FILE}" && -f "${SERVICE_FILE}" ]]; then
        pass "Button validation service unit is installed."
    else
        fail "Button validation service unit is missing."
    fi

    ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -path "*/multi-user.target.wants/${VALIDATION_SERVICE}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${ENABLE_LINK}" && -L "${ENABLE_LINK}" ]]; then
        pass "Button validation service is enabled in the custom image."
    else
        fail "Button validation service enable symlink is missing."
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
