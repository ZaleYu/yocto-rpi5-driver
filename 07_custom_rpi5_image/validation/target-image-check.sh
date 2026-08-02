#!/usr/bin/env bash

#
# Validate the custom image identity and integrated Raspberry Pi button stack.
# The default mode is non-interactive. --event-test adds one physical button
# press/release test.
#

set -uo pipefail

RELEASE_FILE="/etc/zale-image-release"
MODULE_NAME="rpi_button_input"
VALIDATOR="/usr/bin/rpi-button-validate"
INTERACTIVE_TEST="/usr/bin/rpi-button-test"
SERVICE_NAME="rpi-button-validation.service"
DT_COMPATIBLE="/sys/firmware/devicetree/base/rpi-button/compatible"
RUN_EVENT_TEST=0
EVENT_TIMEOUT=30

usage()
{
    cat <<'USAGE'
Usage:
    ./target-image-check.sh [options]

Options:
    --event-test       Wait for a physical button press and release.
    --timeout SEC      Event-test timeout; default is 30 seconds.
    -h, --help         Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --event-test)
            RUN_EVENT_TEST=1
            shift
            ;;

        --timeout)
            if [[ $# -lt 2 || ! "$2" =~ ^[1-9][0-9]*$ ]]; then
                echo "ERROR: --timeout requires a positive integer." >&2
                exit 1
            fi

            EVENT_TIMEOUT="$2"
            shift 2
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

echo "Custom Raspberry Pi 5 Image Target Validation"
echo "=============================================="
echo

if [[ "$(uname -m)" == "aarch64" ]]; then
    pass "Target architecture is aarch64."
else
    fail "Expected aarch64, detected $(uname -m)."
fi

if [[ -f "${RELEASE_FILE}" ]]; then
    pass "Custom image identity file exists."
    echo
    cat "${RELEASE_FILE}"
    echo

    if grep -Fqx 'IMAGE_NAME=zale-rpi5-image' "${RELEASE_FILE}" &&
            grep -Fqx 'PROJECT_STAGE=07_custom_rpi5_image' \
                "${RELEASE_FILE}" &&
            grep -Fqx 'TARGET_MACHINE=raspberrypi5' \
                "${RELEASE_FILE}" &&
            grep -Fqx 'FEATURE_SET=rpi-button-driver' \
                "${RELEASE_FILE}" &&
            grep -Fqx 'PACKAGEGROUP=packagegroup-zale-rpi5' \
                "${RELEASE_FILE}"; then
        pass "Custom image identity content is valid."
    else
        fail "Custom image identity content is incomplete."
    fi
else
    fail "Custom image identity file is missing."
fi

if [[ -r /proc/1/comm && "$(cat /proc/1/comm)" == "systemd" ]]; then
    pass "systemd is running as PID 1."
else
    fail "systemd is not running as PID 1."
fi

if [[ -r "${DT_COMPATIBLE}" ]] &&
        tr -d '\0' < "${DT_COMPATIBLE}" |
        grep -Fqx 'zale,rpi-button-input'; then
    pass "Device Tree overlay node has the expected compatible string."
else
    fail "Device Tree overlay node is missing or incorrect."
fi

if grep -q "^${MODULE_NAME}[[:space:]]" /proc/modules; then
    pass "${MODULE_NAME} is loaded."
else
    fail "${MODULE_NAME} is not loaded."
fi

if command -v modinfo >/dev/null 2>&1; then
    VERMAGIC="$(
        modinfo -F vermagic "${MODULE_NAME}" 2>/dev/null || true
    )"

    if [[ "${VERMAGIC}" == "$(uname -r)"* ]]; then
        pass "Module vermagic matches the running kernel."
    else
        warn "Module vermagic does not begin with $(uname -r)."
    fi
else
    warn "modinfo is unavailable."
fi

BOUND_DEVICE="$(
    find /sys/bus/platform/drivers/rpi_button_input \
        -mindepth 1 \
        -maxdepth 1 \
        -type l \
        ! -name module \
        -print \
        -quit 2>/dev/null || true
)"

if [[ -n "${BOUND_DEVICE}" ]]; then
    pass "Platform Driver has a bound device."
    echo "       ${BOUND_DEVICE}"
else
    fail "Platform Driver has no bound device."
fi

AUTOLOAD_FILE="$(
    grep -RFl "${MODULE_NAME}" \
        /etc/modules-load.d 2>/dev/null |
        head -n 1 || true
)"

if [[ -n "${AUTOLOAD_FILE}" && -f "${AUTOLOAD_FILE}" ]]; then
    pass "Module autoload configuration exists."
else
    fail "Module autoload configuration is missing."
fi

if [[ -x "${VALIDATOR}" ]]; then
    VALIDATION_OUTPUT="$("${VALIDATOR}" --timeout 5 2>&1)"
    VALIDATION_STATUS=$?

    echo
    echo "${VALIDATION_OUTPUT}"

    if [[ ${VALIDATION_STATUS} -eq 0 ]] &&
            grep -Fq 'Status: PASS' <<< "${VALIDATION_OUTPUT}"; then
        pass "Non-interactive button Driver validation passed."
    else
        fail "Non-interactive button Driver validation failed."
    fi
else
    fail "rpi-button-validate is missing."
fi

if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-enabled --quiet "${SERVICE_NAME}"; then
        pass "${SERVICE_NAME} is enabled."
    else
        fail "${SERVICE_NAME} is not enabled."
    fi

    if systemctl is-active --quiet "${SERVICE_NAME}"; then
        pass "${SERVICE_NAME} is active."
    else
        fail "${SERVICE_NAME} is not active."
    fi

    RESULT="$(
        systemctl show "${SERVICE_NAME}" \
            -p Result \
            --value 2>/dev/null || true
    )"

    if [[ "${RESULT}" == "success" ]]; then
        pass "Validation service Result is success."
    else
        fail "Validation service Result is ${RESULT}."
    fi
else
    fail "systemctl is unavailable."
fi

if command -v journalctl >/dev/null 2>&1; then
    if journalctl -b -u "${SERVICE_NAME}" --no-pager 2>/dev/null |
            grep -Fq 'Status: PASS'; then
        pass "Journal contains successful boot validation."
    else
        warn "Successful validation text was not found in the journal."
    fi
else
    warn "journalctl is unavailable."
fi

if command -v dmesg >/dev/null 2>&1; then
    DRIVER_LOGS="$(
        dmesg 2>/dev/null |
            grep -E \
                'Raspberry Pi GPIO button input Driver|Raspberry Pi GPIO button input driver|button IRQ number' |
            tail -n 20 || true
    )"

    if [[ -n "${DRIVER_LOGS}" ]]; then
        pass "Kernel log contains button Driver probe messages."
        echo "${DRIVER_LOGS}"
    else
        warn "Button Driver probe messages were not found in dmesg."
    fi
fi

if [[ "${RUN_EVENT_TEST}" -eq 1 ]]; then
    echo
    echo "Physical button event test"
    echo "--------------------------"

    if [[ -x "${INTERACTIVE_TEST}" ]]; then
        if "${INTERACTIVE_TEST}" --timeout "${EVENT_TIMEOUT}"; then
            pass "Physical press/release event test passed."
        else
            fail "Physical press/release event test failed."
        fi
    else
        fail "rpi-button-test is missing."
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
