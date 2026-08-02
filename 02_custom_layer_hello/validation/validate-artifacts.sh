#!/usr/bin/env bash

#
# Validate that the custom package was installed into the generated image.
#
# Usage:
#
#   ./validation/validate-artifacts.sh
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=../environment.conf
source "${CONFIG_FILE}"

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
    local pattern="$1"

    find -L "${DEPLOY_DIR}" \
        -maxdepth 1 \
        -type f \
        -name "${pattern}" \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr |
        head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }'
}

mkdir -p "${OUTPUT_DIR}"

REPORT_FILE="${OUTPUT_DIR}/artifact-validation.txt"
exec > >(tee "${REPORT_FILE}") 2>&1

echo "Custom Hello Image Artifact Validation"
echo "======================================"
echo
echo "Deploy directory: ${DEPLOY_DIR}"
echo

if [[ -d "${DEPLOY_DIR}" ]]; then
    pass "Deploy directory exists."
else
    fail "Deploy directory does not exist."
fi

IMAGE_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2")"

if [[ -n "${IMAGE_PATH}" && -f "${IMAGE_PATH}" ]]; then
    pass "Compressed WIC image found: $(basename "${IMAGE_PATH}")"

    if command -v bzip2 >/dev/null 2>&1 &&
            bzip2 -t "${IMAGE_PATH}" 2>/dev/null; then
        pass "Compressed WIC image passed its integrity check."
    else
        fail "Compressed WIC image failed its integrity check."
    fi
else
    fail "Compressed WIC image was not found."
fi

BMAP_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.wic.bmap")"

if [[ -n "${BMAP_PATH}" && -f "${BMAP_PATH}" ]]; then
    pass "WIC block map found: $(basename "${BMAP_PATH}")"
else
    fail "WIC block map was not found."
fi

MANIFEST_PATH="$(latest_match "${IMAGE_RECIPE}-${MACHINE}*.manifest")"

if [[ -n "${MANIFEST_PATH}" && -f "${MANIFEST_PATH}" ]]; then
    pass "Image package manifest found: $(basename "${MANIFEST_PATH}")"

    if grep -Eq \
            "^${APPLICATION_RECIPE}([[:space:]]|$)" \
            "${MANIFEST_PATH}"; then
        pass "Image manifest contains ${APPLICATION_RECIPE}."
    else
        fail "Image manifest does not contain ${APPLICATION_RECIPE}."
    fi
else
    fail "Image package manifest was not found."
fi

ROOTFS_BINARY="$(
    find "${BUILD_DIR}/tmp/work" \
        -path "*/${IMAGE_RECIPE}/*/rootfs${APPLICATION_TARGET_PATH}" \
        -type f \
        -print 2>/dev/null |
        sort |
        tail -n 1
)"

if [[ -n "${ROOTFS_BINARY}" && -f "${ROOTFS_BINARY}" ]]; then
    pass "Image root filesystem contains ${APPLICATION_TARGET_PATH}."

    if [[ -x "${ROOTFS_BINARY}" ]]; then
        pass "Installed application is executable."
    else
        fail "Installed application is not executable."
    fi

    if command -v file >/dev/null 2>&1; then
        FILE_DESCRIPTION="$(file "${ROOTFS_BINARY}")"
        echo "       ${FILE_DESCRIPTION}"

        if grep -Eqi 'ARM aarch64|ARM64' <<< "${FILE_DESCRIPTION}"; then
            pass "Installed application is an ARM64 executable."
        else
            warn "Could not confirm ARM64 architecture from file output."
        fi
    fi
else
    fail "Image root filesystem does not contain ${APPLICATION_TARGET_PATH}."
fi

echo
echo "Summary"
echo "-------"
echo
echo "PASS: ${PASS_COUNT}"
echo "WARN: ${WARN_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo
    echo "Result: FAIL"
    exit 1
fi

echo
echo "Result: PASS"
exit 0
