#!/usr/bin/env bash

#
# Validate the image, root filesystem, application, and systemd service files.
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

echo "systemd Service Image Artifact Validation"
echo "========================================="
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

    if grep -Eq '^systemd([[:space:]]|$)' "${MANIFEST_PATH}"; then
        pass "Image manifest contains systemd."
    else
        fail "Image manifest does not contain the systemd package."
    fi
else
    fail "Image package manifest was not found."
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
    pass "Image root filesystem staging directory was found."
    echo "       ${ROOTFS_DIR}"
else
    fail "Image root filesystem staging directory was not found."
fi

if [[ -n "${ROOTFS_DIR}" ]]; then
    ROOTFS_BINARY="${ROOTFS_DIR}${APPLICATION_TARGET_PATH}"

    if [[ -f "${ROOTFS_BINARY}" ]]; then
        pass "Image root filesystem contains ${APPLICATION_TARGET_PATH}."

        if [[ -x "${ROOTFS_BINARY}" ]]; then
            pass "Installed application is executable."
        else
            fail "Installed application is not executable."
        fi

        FILE_DESCRIPTION="$(file "${ROOTFS_BINARY}")"
        echo "       ${FILE_DESCRIPTION}"

        if grep -Eqi 'ARM aarch64|ARM64' <<< "${FILE_DESCRIPTION}"; then
            pass "Installed application is an ARM64 executable."
        else
            warn "Could not confirm ARM64 architecture from file output."
        fi
    else
        fail "Image root filesystem does not contain ${APPLICATION_TARGET_PATH}."
    fi

    ROOTFS_SERVICE="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/system/${SERVICE_NAME}" \
            -print \
            -quit
    )"

    if [[ -n "${ROOTFS_SERVICE}" && -f "${ROOTFS_SERVICE}" ]]; then
        pass "Installed service unit was found."
        echo "       ${ROOTFS_SERVICE}"

        if grep -Fq \
                'ExecStart=/usr/bin/zale-hello --service-start' \
                "${ROOTFS_SERVICE}" &&
                grep -Fq \
                    'ExecStop=/usr/bin/zale-hello --service-stop' \
                    "${ROOTFS_SERVICE}"; then
            pass "Installed unit contains the expected lifecycle commands."
        else
            fail "Installed unit lifecycle commands are incorrect."
        fi
    else
        fail "Installed service unit was not found."
    fi

    ENABLE_LINK="$(
        find "${ROOTFS_DIR}/etc/systemd/system" \
            -type l \
            -path "*/${SERVICE_TARGET}.wants/${SERVICE_NAME}" \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${ENABLE_LINK}" && -L "${ENABLE_LINK}" ]]; then
        pass "Service enable symlink exists."
        echo "       ${ENABLE_LINK} -> $(readlink "${ENABLE_LINK}")"
    else
        fail "Service enable symlink was not found."
    fi

    SYSTEMD_PID1="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -path "*/systemd/systemd" \
            -perm /111 \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${SYSTEMD_PID1}" ]]; then
        pass "systemd PID 1 executable is present."
        echo "       ${SYSTEMD_PID1}"
    else
        fail "systemd PID 1 executable was not found."
    fi

    SYSTEMCTL_PATH="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -name systemctl \
            -perm /111 \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${SYSTEMCTL_PATH}" ]]; then
        pass "systemctl is present in the image."
    else
        fail "systemctl was not found in the image."
    fi

    JOURNALCTL_PATH="$(
        find "${ROOTFS_DIR}" \
            -type f \
            -name journalctl \
            -perm /111 \
            -print \
            -quit 2>/dev/null
    )"

    if [[ -n "${JOURNALCTL_PATH}" ]]; then
        pass "journalctl is present in the image."
    else
        warn "journalctl was not found in the image."
    fi

    if [[ ! -e "${ROOTFS_DIR}${SERVICE_MARKER}" ]]; then
        pass "Volatile runtime marker is not incorrectly stored in the image."
    else
        fail "Runtime marker should not exist in the static image."
    fi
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
