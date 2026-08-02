#!/usr/bin/env bash

# Validate the module, device node, test application, and optional reload flow
# on the Raspberry Pi 5 target.

set -uo pipefail

MODULE_NAME="simple_misc_rw_drv"
DEVICE_NODE="/dev/simple_misc_rw"
TEST_APP="/usr/bin/simple-misc-rw-test"
RUN_RELOAD_TEST=0

usage()
{
    cat <<'USAGE'
Usage:
    ./target-module-check.sh [option]

Options:
    --reload-test    Unload and reload the module. Must run as root.
    -h, --help       Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --reload-test)
            RUN_RELOAD_TEST=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $1" >&2
            usage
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

echo "Local Kernel Module Target Validation"
echo "====================================="
echo

if [[ "$(uname -m)" == "aarch64" ]]; then
    pass "Target architecture is aarch64."
else
    fail "Expected aarch64, detected $(uname -m)."
fi

if grep -q "^${MODULE_NAME}[[:space:]]" /proc/modules; then
    pass "${MODULE_NAME} is loaded."
else
    fail "${MODULE_NAME} is not loaded."
fi

if [[ -c "${DEVICE_NODE}" ]]; then
    pass "${DEVICE_NODE} exists and is a character device."
else
    fail "${DEVICE_NODE} is missing or is not a character device."
fi

if [[ -x "${TEST_APP}" ]]; then
    pass "Userspace test application is installed."
else
    fail "Userspace test application is missing."
fi

if command -v modinfo >/dev/null 2>&1; then
    MODINFO_NAME="$(modinfo -F name "${MODULE_NAME}" 2>/dev/null || true)"
    MODINFO_LICENSE="$(modinfo -F license "${MODULE_NAME}" 2>/dev/null || true)"
    MODINFO_VERMAGIC="$(modinfo -F vermagic "${MODULE_NAME}" 2>/dev/null || true)"

    echo "Module name:    ${MODINFO_NAME}"
    echo "Module license: ${MODINFO_LICENSE}"
    echo "Module vermagic:${MODINFO_VERMAGIC}"

    [[ "${MODINFO_NAME}" == "${MODULE_NAME}" ]] &&
        pass "modinfo reports the expected module name." ||
        fail "modinfo reports an unexpected module name."

    [[ "${MODINFO_LICENSE}" == "GPL" ]] &&
        pass "modinfo reports GPL license." ||
        warn "Unexpected module license: ${MODINFO_LICENSE}"

    if [[ "${MODINFO_VERMAGIC}" == "$(uname -r)"* ]]; then
        pass "Module vermagic matches the running kernel release."
    else
        warn "Module vermagic does not begin with $(uname -r)."
    fi
else
    warn "modinfo is unavailable."
fi

AUTOLOAD_FILE="$(grep -RFl "${MODULE_NAME}" /etc/modules-load.d 2>/dev/null |
    head -n 1 || true)"

if [[ -n "${AUTOLOAD_FILE}" ]]; then
    pass "Module autoload configuration exists."
    echo "       ${AUTOLOAD_FILE}"
else
    fail "Module autoload configuration was not found."
fi

if [[ -x "${TEST_APP}" && -c "${DEVICE_NODE}" ]]; then
    echo
    echo "Userspace round-trip test"
    echo "-------------------------"
    TEST_OUTPUT="$(${TEST_APP} --check 2>&1)"
    TEST_STATUS=$?
    echo "${TEST_OUTPUT}"

    if [[ "${TEST_STATUS}" -eq 0 ]] &&
            grep -Fq 'Status: PASS' <<< "${TEST_OUTPUT}"; then
        pass "Userspace round-trip test passed."
    else
        fail "Userspace round-trip test failed."
    fi
fi

if command -v dmesg >/dev/null 2>&1; then
    LOG_OUTPUT="$(dmesg 2>/dev/null | grep 'simple_misc_rw:' | tail -n 30 || true)"

    if [[ -n "${LOG_OUTPUT}" ]]; then
        pass "Kernel log contains simple_misc_rw messages."
        echo
        echo "Recent module messages:"
        echo "${LOG_OUTPUT}"
    else
        warn "No simple_misc_rw messages were found in dmesg."
    fi
fi

if [[ "${RUN_RELOAD_TEST}" -eq 1 ]]; then
    echo
    echo "Module reload test"
    echo "------------------"

    if [[ "$(id -u)" -ne 0 ]]; then
        fail "Reload test must run as root."
    elif ! command -v modprobe >/dev/null 2>&1; then
        fail "modprobe is unavailable."
    else
        if modprobe -r "${MODULE_NAME}"; then
            pass "Module unload succeeded."
        else
            fail "Module unload failed."
        fi

        sleep 1

        if [[ ! -e "${DEVICE_NODE}" ]]; then
            pass "Device node was removed after unload."
        else
            fail "Device node still exists after unload."
        fi

        if modprobe "${MODULE_NAME}"; then
            pass "Module reload succeeded."
        else
            fail "Module reload failed."
        fi

        sleep 1

        if [[ -c "${DEVICE_NODE}" ]]; then
            pass "Device node was recreated after reload."
        else
            fail "Device node was not recreated after reload."
        fi

        if [[ -x "${TEST_APP}" ]] && "${TEST_APP}" --round-trip reload-test; then
            pass "Round-trip test passed after reload."
        else
            fail "Round-trip test failed after reload."
        fi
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
