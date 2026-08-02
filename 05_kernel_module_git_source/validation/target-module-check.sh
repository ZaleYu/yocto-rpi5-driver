#!/usr/bin/env bash

# Validate the Git-sourced module and test application on Raspberry Pi 5.

set -uo pipefail

MODULE_NAME="simple_misc_rw_drv"
DEVICE_NODE="/dev/simple_misc_rw"
TEST_APP="/usr/bin/simple-misc-rw-test"
RUN_RELOAD_TEST=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --reload-test) RUN_RELOAD_TEST=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--reload-test]"
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
pass() { PASS_COUNT=$((PASS_COUNT + 1)); echo "[PASS] $1"; }
warn() { WARN_COUNT=$((WARN_COUNT + 1)); echo "[WARN] $1"; }
fail() { FAIL_COUNT=$((FAIL_COUNT + 1)); echo "[FAIL] $1"; }

echo "Git-Sourced Kernel Module Target Validation"
echo "==========================================="

[[ "$(uname -m)" == "aarch64" ]] &&
    pass "Target architecture is aarch64." ||
    fail "Expected aarch64, detected $(uname -m)."

grep -q "^${MODULE_NAME}[[:space:]]" /proc/modules &&
    pass "${MODULE_NAME} is loaded." ||
    fail "${MODULE_NAME} is not loaded."

[[ -c "${DEVICE_NODE}" ]] &&
    pass "${DEVICE_NODE} is a character device." ||
    fail "${DEVICE_NODE} is missing or invalid."

[[ -x "${TEST_APP}" ]] &&
    pass "Userspace test application is installed." ||
    fail "Userspace test application is missing."

if command -v modinfo >/dev/null 2>&1; then
    NAME="$(modinfo -F name "${MODULE_NAME}" 2>/dev/null || true)"
    VERMAGIC="$(modinfo -F vermagic "${MODULE_NAME}" 2>/dev/null || true)"

    [[ "${NAME}" == "${MODULE_NAME}" ]] &&
        pass "modinfo reports the expected module name." ||
        fail "modinfo reports '${NAME}'."

    [[ "${VERMAGIC}" == "$(uname -r)"* ]] &&
        pass "Module vermagic matches the running kernel." ||
        warn "Module vermagic does not begin with $(uname -r)."
else
    warn "modinfo is unavailable."
fi

AUTOLOAD_FILE="$(
    grep -RFl "${MODULE_NAME}" /etc/modules-load.d 2>/dev/null |
        head -n 1 || true
)"
[[ -f "${AUTOLOAD_FILE}" ]] &&
    pass "Module autoload configuration exists." ||
    fail "Module autoload configuration is missing."

if [[ -x "${TEST_APP}" && -c "${DEVICE_NODE}" ]]; then
    TEST_OUTPUT="$("${TEST_APP}" --check 2>&1)"
    TEST_STATUS=$?
    echo "${TEST_OUTPUT}"

    [[ ${TEST_STATUS} -eq 0 ]] &&
        grep -Fq 'Status: PASS' <<< "${TEST_OUTPUT}" &&
        pass "Userspace round-trip test passed." ||
        fail "Userspace round-trip test failed."
fi

if command -v dmesg >/dev/null 2>&1; then
    LOGS="$(dmesg 2>/dev/null | grep 'simple_misc_rw:' | tail -n 30 || true)"
    if [[ -n "${LOGS}" ]]; then
        pass "Kernel log contains driver messages."
        echo "${LOGS}"
    else
        warn "No simple_misc_rw messages were found in dmesg."
    fi
fi

if [[ ${RUN_RELOAD_TEST} -eq 1 ]]; then
    if [[ "$(id -u)" -ne 0 ]]; then
        fail "Reload test must run as root."
    else
        modprobe -r "${MODULE_NAME}" && pass "Module unload succeeded." ||
            fail "Module unload failed."
        sleep 1
        [[ ! -e "${DEVICE_NODE}" ]] &&
            pass "Device node disappeared after unload." ||
            fail "Device node remains after unload."

        modprobe "${MODULE_NAME}" && pass "Module reload succeeded." ||
            fail "Module reload failed."
        sleep 1
        [[ -c "${DEVICE_NODE}" ]] &&
            pass "Device node reappeared after reload." ||
            fail "Device node did not reappear."

        "${TEST_APP}" --round-trip git-reload-test &&
            pass "Round-trip test passed after reload." ||
            fail "Round-trip test failed after reload."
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
