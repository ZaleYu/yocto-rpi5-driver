#!/usr/bin/env bash

# Validate image artifacts, module installation, test application, autoload
# configuration, and package manifest entries.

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
    find -L "${DEPLOY_DIR}" -maxdepth 1 -type f -name "$1" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
}

mkdir -p "${OUTPUT_DIR}"
exec > >(tee "${OUTPUT_DIR}/artifact-validation.txt") 2>&1

echo "Git-Sourced Kernel Module Image Validation"
echo "==========================================="

[[ -d "${DEPLOY_DIR}" ]] && pass "Deploy directory exists." ||
    fail "Deploy directory does not exist."

IMAGE_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2")"
BMAP_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap")"
MANIFEST_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.manifest")"

[[ -f "${IMAGE_PATH}" ]] && pass "Compressed WIC image exists." ||
    fail "Compressed WIC image is missing."
[[ -f "${BMAP_PATH}" ]] && pass "WIC block map exists." ||
    fail "WIC block map is missing."

if [[ -f "${IMAGE_PATH}" ]] && bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
    pass "Compressed WIC image passes integrity validation."
else
    fail "Compressed WIC image integrity validation failed."
fi

if [[ -f "${MANIFEST_PATH}" ]]; then
    pass "Image manifest exists."

    grep -Eq "^${MODULE_PACKAGE}([[:space:]]|$)" "${MANIFEST_PATH}" &&
        pass "Manifest contains ${MODULE_PACKAGE}." ||
        fail "Manifest does not contain ${MODULE_PACKAGE}."

    grep -Eq "^${TEST_RECIPE}([[:space:]]|$)" "${MANIFEST_PATH}" &&
        pass "Manifest contains ${TEST_RECIPE}." ||
        fail "Manifest does not contain ${TEST_RECIPE}."
else
    fail "Image manifest is missing."
fi

ROOTFS_DIR="$(
    find "${BUILD_DIR}/tmp/work" -type d \
        -path "*/${IMAGE_RECIPE}/*/rootfs" -print 2>/dev/null |
        sort | tail -n 1
)"

if [[ -d "${ROOTFS_DIR}" ]]; then
    pass "Image root filesystem staging directory exists."
else
    fail "Image root filesystem staging directory is missing."
fi

if [[ -n "${ROOTFS_DIR}" ]]; then
    MODULE_PATH="$(
        find "${ROOTFS_DIR}/lib/modules" -type f \
            -name "${MODULE_FILE}*" -print -quit 2>/dev/null
    )"

    if [[ -f "${MODULE_PATH}" ]]; then
        pass "Git-sourced kernel module is installed."
        file "${MODULE_PATH}"
    else
        fail "Kernel module is missing from the image."
    fi

    TEST_PATH="${ROOTFS_DIR}${TEST_TARGET_PATH}"
    [[ -x "${TEST_PATH}" ]] &&
        pass "Userspace test application is installed and executable." ||
        fail "Userspace test application is missing."

    AUTOLOAD_FILE="$(
        grep -RFl "${MODULE_NAME}" \
            "${ROOTFS_DIR}/etc/modules-load.d" 2>/dev/null |
            head -n 1 || true
    )"

    if [[ -f "${AUTOLOAD_FILE}" ]]; then
        pass "Module autoload configuration exists."
        echo "       ${AUTOLOAD_FILE}"
    else
        fail "Module autoload configuration is missing."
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
