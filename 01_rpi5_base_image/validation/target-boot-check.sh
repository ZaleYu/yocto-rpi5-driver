#!/usr/bin/env bash

#
# Basic runtime validation for the Raspberry Pi 5 base image.
#
# Run this script on the Raspberry Pi 5 after the generated image boots.
# The script does not assume that systemd, SSH, or a graphical desktop is
# installed.
#
# Usage on the target:
#
#   chmod +x target-boot-check.sh
#   ./target-boot-check.sh | tee target-boot-check.txt
#

set -uo pipefail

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

echo "Raspberry Pi 5 Base Image Boot Validation"
echo "========================================="
echo

if [[ -r /proc/device-tree/model ]]; then
    MODEL="$(tr -d '\0' < /proc/device-tree/model)"
    echo "Detected model: ${MODEL}"

    if [[ "${MODEL}" == *"Raspberry Pi 5"* ]]; then
        pass "Device Tree identifies a Raspberry Pi 5."
    else
        fail "Unexpected machine model: ${MODEL}"
    fi
else
    fail "Cannot read /proc/device-tree/model."
fi

ARCHITECTURE="$(uname -m)"
KERNEL_VERSION="$(uname -r)"

echo "Architecture:   ${ARCHITECTURE}"
echo "Kernel version: ${KERNEL_VERSION}"

if [[ "${ARCHITECTURE}" == "aarch64" ]]; then
    pass "The target is running a 64-bit ARM userspace/kernel architecture."
else
    fail "Expected aarch64 but detected ${ARCHITECTURE}."
fi

if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    echo "Operating system: ${PRETTY_NAME:-unknown}"

    if [[ "${ID:-}" == "poky" || "${NAME:-}" == *"Poky"* ]]; then
        pass "The root filesystem identifies the Poky distribution."
    else
        warn "The distribution is not identified as Poky."
    fi
else
    fail "/etc/os-release is missing."
fi

if awk '$2 == "/" { found = 1 } END { exit !found }' /proc/mounts; then
    pass "The root filesystem is mounted."
else
    fail "The root filesystem mount was not found."
fi

if [[ -r /proc/1/comm ]]; then
    INIT_NAME="$(cat /proc/1/comm)"
    pass "PID 1 is running: ${INIT_NAME}."
else
    fail "Cannot inspect PID 1."
fi

if [[ -d /lib/modules/"${KERNEL_VERSION}" ]]; then
    pass "Matching kernel module directory exists."
else
    warn "Matching kernel module directory was not found."
fi

if command -v ip >/dev/null 2>&1; then
    if ip -o link show 2>/dev/null | grep -q 'state UP'; then
        pass "At least one network interface is up."
    else
        warn "No active network interface was detected."
    fi
else
    warn "The ip command is not installed; network state was not checked."
fi

if command -v dmesg >/dev/null 2>&1; then
    ERROR_LINES="$(dmesg 2>/dev/null |
        grep -Ei 'kernel panic|Oops:|BUG:|VFS: Unable to mount root' || true)"

    if [[ -z "${ERROR_LINES}" ]]; then
        pass "No obvious fatal kernel error pattern was found in dmesg."
    else
        fail "Fatal kernel error pattern detected in dmesg."
        echo "${ERROR_LINES}"
    fi
else
    warn "dmesg is unavailable."
fi

echo
echo "Runtime Information"
echo "-------------------"
echo
printf "Hostname:      "
hostname 2>/dev/null || echo "unknown"
printf "Uptime:        "
cut -d' ' -f1 /proc/uptime 2>/dev/null || echo "unknown"
printf "Command line:  "
cat /proc/cmdline 2>/dev/null || echo "unknown"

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
