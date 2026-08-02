#!/usr/bin/env bash

# Validate the image, module, test application, and autoload configuration.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
pass() { PASS_COUNT=$((PASS_COUNT + 1)); echo "[PASS] $1"; }
warn() { WARN_COUNT=$((WARN_COUNT + 1)); echo "[WARN] $1"; }
fail() { FAIL_COUNT=$((FAIL_COUNT + 1)); echo "[FAIL] $1"; }

latest_match()
{
    local pattern="$1"
    find -L "${DEPLOY_DIR}" -maxdepth 1 -type f -name "${pattern}" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
}

mkdir -p "${OUTPUT_DIR}"
exec > >(tee "${OUTPUT_DIR}/artifact-validation.txt") 2>&1

echo "Local Kernel Module Image Validation"
echo "===================================="

if [[ -d "${DEPLOY_DIR}" ]]; then
    pass "Deploy directory exists."
else
    fail "Deploy directory does not exist."
fi

IMAGE_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2")"
BMAP_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap")"
MANIFEST_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.manifest")"

[[ -n "${IMAGE_PATH}" && -f "${IMAGE_PATH}" ]] &&
    pass "Compressed WIC image exists." || fail "WIC image is missing."
[[ -n "${BMAP_PATH}" && -f "${BMAP_PATH}" ]] &&
    pass "WIC block map exists." || fail "WIC block map is missing."

if [[ -n "${IMAGE_PATH}" ]] && bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
    pass "Compressed WIC image passes integrity validation."
else
    fail "Compressed WIC image integrity validation failed."
fi

if [[ -n "${MANIFEST_PATH}" && -f "${MANIFEST_PATH}" ]]; then
    pass "Image manifest exists."

    if grep -Eq "^${MODULE_PACKAGE}([[:space:]]|$)" "${MANIFEST_PATH}"; then
        pass "Manifest contains ${MODULE_PACKAGE}."
    else
        fail "Manifest does not contain ${MODULE_PACKAGE}."
    fi

    if grep -Eq "^${TEST_RECIPE}([[:space:]]|$)" "${MANIFEST_PATH}"; then
        pass "Manifest contains ${TEST_RECIPE}."
    else
        fail "Manifest does not contain ${TEST_RECIPE}."
    fi
else
    fail "Image manifest is missing."
fi

ROOTFS_DIR="$(
    find "${BUILD_DIR}/tmp/work" -type d \
        -path "*/${IMAGE_RECIPE}/*/rootfs" -print 2>/dev/null |
        sort | tail -n 1
)"

if [[ -n "${ROOTFS_DIR}" && -d "${ROOTFS_DIR}" ]]; then
    pass "Image root filesystem staging directory exists."
else
    fail "Image root filesystem staging directory is missing."
fi

if [[ -n "${ROOTFS_DIR}" ]]; then
    MODULE_PATH="$(
        find "${ROOTFS_DIR}/lib/modules" -type f \
            -name "${MODULE_FILE}*" -print -quit 2>/dev/null
    )"

    if [[ -n "${MODULE_PATH}" && -f "${MODULE_PATH}" ]]; then
        pass "Kernel module is installed in the image."
        echo "       ${MODULE_PATH}"

        FILE_DESCRIPTION="$(file "${MODULE_PATH}")"
        echo "       ${FILE_DESCRIPTION}"
        if grep -Eqi 'ARM aarch64|ARM64' <<< "${FILE_DESCRIPTION}"; then
            pass "Kernel module is built for ARM64."
        else
            warn "Could not confirm ARM64 from file output."
        fi

        if command -v modinfo >/dev/null 2>&1; then
            MODULE_INFO_NAME="$(modinfo -F name "${MODULE_PATH}" 2>/dev/null || true)"
            MODULE_INFO_LICENSE="$(modinfo -F license "${MODULE_PATH}" 2>/dev/null || true)"

            [[ "${MODULE_INFO_NAME}" == "${MODULE_NAME}" ]] &&
                pass "modinfo reports the expected module name." ||
                warn "modinfo module name was unexpected: ${MODULE_INFO_NAME}"

            [[ "${MODULE_INFO_LICENSE}" == "GPL" ]] &&
                pass "modinfo reports the GPL license." ||
                warn "modinfo license was unexpected: ${MODULE_INFO_LICENSE}"
        else
            warn "Host modinfo is unavailable."
        fi
    else
        fail "Kernel module is missing from the image root filesystem."
    fi

    TEST_PATH="${ROOTFS_DIR}${TEST_TARGET_PATH}"
    if [[ -x "${TEST_PATH}" ]]; then
        pass "Userspace test application is installed and executable."
        FILE_DESCRIPTION="$(file "${TEST_PATH}")"
        echo "       ${FILE_DESCRIPTION}"
        if grep -Eqi 'ARM aarch64|ARM64' <<< "${FILE_DESCRIPTION}"; then
            pass "Userspace test application is built for ARM64."
        else
            warn "Could not confirm test application architecture."
        fi
    else
        fail "Userspace test application is missing or not executable."
    fi

    AUTOLOAD_FILE="$(
        grep -RFl "${MODULE_NAME}" \
            "${ROOTFS_DIR}/etc/modules-load.d" 2>/dev/null |
            head -n 1 || true
    )"

    if [[ -n "${AUTOLOAD_FILE}" && -f "${AUTOLOAD_FILE}" ]]; then
        pass "Module autoload configuration exists."
        echo "       ${AUTOLOAD_FILE}"
        cat "${AUTOLOAD_FILE}"
    else
        fail "Module autoload configuration was not found."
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
