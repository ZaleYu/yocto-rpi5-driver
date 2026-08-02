#!/usr/bin/env bash

#
# Inspect or rerun the Stage 9 image boot-validation framework on Raspberry Pi 5.
# The default mode is non-destructive and reads the result produced at boot.
#

set -uo pipefail

RESULT_FILE="/var/lib/zale-validation/boot-validation.env"
LOG_FILE="/var/lib/zale-validation/boot-validation.log"
FAILURE_DIAGNOSTICS="/var/lib/zale-validation/failure-diagnostics.txt"
READY_MARKER="/run/zale-boot-validation.ready"
SERVICE_NAME="zale-boot-validation.service"
FAILURE_SERVICE="zale-boot-validation-failure.service"
SUMMARY_COMMAND="/usr/bin/zale-boot-validation-summary"
INTERACTIVE_TEST="/usr/bin/rpi-button-test"
RUN_RERUN=0
RUN_EVENT_TEST=0
SHOW_FAILURE=0
EVENT_TIMEOUT=30

usage()
{
    cat <<'USAGE'
Usage:
    ./target-boot-validation-check.sh [options]

Options:
    --rerun            Restart boot validation and inspect the new result.
    --event-test       Wait for one physical button press and release.
    --timeout SEC      Event-test timeout; default is 30 seconds.
    --show-failure     Print failure diagnostics when available.
    -h, --help         Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --rerun)
            RUN_RERUN=1
            shift
            ;;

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

        --show-failure)
            SHOW_FAILURE=1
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

result_value()
{
    key="$1"

    if [[ ! -r "${RESULT_FILE}" ]]; then
        return 1
    fi

    sed -n "s/^${key}=//p" "${RESULT_FILE}" | head -n 1
}

wait_for_service()
{
    timeout_seconds=20
    elapsed=0

    while systemctl is-active --quiet "${SERVICE_NAME}" 2>/dev/null; do
        if [[ "$(
                systemctl show "${SERVICE_NAME}" \
                    -p SubState \
                    --value 2>/dev/null
            )" == "exited" ]]; then
            break
        fi

        if (( elapsed >= timeout_seconds )); then
            return 1
        fi

        sleep 1
        elapsed=$((elapsed + 1))
    done

    return 0
}

echo "Stage 9 Manual CI Image Target Check"
echo "===================================="
echo

if [[ "${RUN_RERUN}" -eq 1 ]]; then
    if [[ "$(id -u)" -ne 0 ]]; then
        fail "--rerun must be executed as root."
    elif ! command -v systemctl >/dev/null 2>&1; then
        fail "systemctl is unavailable."
    else
        rm -f "${RESULT_FILE}" "${LOG_FILE}" \
            "${FAILURE_DIAGNOSTICS}" "${READY_MARKER}"

        systemctl reset-failed "${SERVICE_NAME}" "${FAILURE_SERVICE}" || true

        if systemctl restart "${SERVICE_NAME}"; then
            pass "Boot-validation service restart command succeeded."
        else
            warn "Boot-validation service returned failure; diagnostics should be collected."
        fi

        if wait_for_service; then
            pass "Boot-validation service completed its rerun."
        else
            fail "Boot-validation service did not complete within the timeout."
        fi
    fi
fi

if [[ -r /proc/1/comm && "$(cat /proc/1/comm)" == "systemd" ]]; then
    pass "systemd is running as PID 1."
else
    fail "systemd is not running as PID 1."
fi

if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-enabled --quiet "${SERVICE_NAME}"; then
        pass "${SERVICE_NAME} is enabled."
    else
        fail "${SERVICE_NAME} is not enabled."
    fi

    SERVICE_RESULT="$(
        systemctl show "${SERVICE_NAME}" \
            -p Result \
            --value 2>/dev/null || true
    )"

    SERVICE_STATE="$(
        systemctl show "${SERVICE_NAME}" \
            -p ActiveState \
            --value 2>/dev/null || true
    )"

    echo "Service state:  ${SERVICE_STATE:-unknown}"
    echo "Service result: ${SERVICE_RESULT:-unknown}"

    if [[ "${SERVICE_RESULT}" == "success" &&
          "${SERVICE_STATE}" == "active" ]]; then
        pass "Boot-validation service completed successfully."
    else
        fail "Boot-validation service is not in successful active state."
    fi
else
    fail "systemctl is unavailable."
fi

if [[ -f "${RESULT_FILE}" ]]; then
    pass "Machine-readable boot-validation result exists."
    echo
    cat "${RESULT_FILE}"
    echo

    RESULT="$(result_value RESULT || echo unknown)"
    IMAGE_NAME="$(result_value IMAGE_NAME || echo unknown)"
    PROJECT_STAGE="$(result_value PROJECT_STAGE || echo unknown)"
    TARGET_MACHINE="$(result_value TARGET_MACHINE || echo unknown)"
    RESULT_FAIL_COUNT="$(result_value FAIL_COUNT || echo unknown)"

    if [[ "${RESULT}" == "PASS" ]]; then
        pass "Boot-validation result is PASS."
    else
        fail "Boot-validation result is ${RESULT}."
    fi

    if [[ "${IMAGE_NAME}" == "zale-rpi5-image" &&
          "${PROJECT_STAGE}" == "09_ci_manual_configuration" &&
          "${TARGET_MACHINE}" == "raspberrypi5" ]]; then
        pass "Result identifies the expected image, stage, and machine."
    else
        fail "Result image identity is incorrect."
    fi

    if [[ "${RESULT_FAIL_COUNT}" == "0" ]]; then
        pass "Result reports zero failed checks."
    else
        fail "Result reports ${RESULT_FAIL_COUNT} failed checks."
    fi
else
    fail "Machine-readable boot-validation result is missing."
fi

if [[ -f "${LOG_FILE}" ]]; then
    pass "Detailed boot-validation log exists."
else
    fail "Detailed boot-validation log is missing."
fi

if [[ -f "${READY_MARKER}" ]] &&
        grep -Fqx 'result=PASS' "${READY_MARKER}"; then
    pass "Runtime ready marker confirms PASS."
else
    fail "Runtime ready marker is missing or invalid."
fi

if [[ ! -f "${FAILURE_DIAGNOSTICS}" ]]; then
    pass "No failure diagnostics file was generated for the passing boot."
else
    warn "A failure diagnostics file exists; it may indicate a previous failure."
fi

if [[ -x "${SUMMARY_COMMAND}" ]]; then
    pass "Boot-validation summary command is installed."
else
    fail "Boot-validation summary command is missing."
fi

if command -v journalctl >/dev/null 2>&1; then
    if journalctl -b -u "${SERVICE_NAME}" --no-pager 2>/dev/null |
            grep -Fq 'Boot validation completed: PASS.'; then
        pass "Current-boot journal contains the PASS completion message."
    else
        fail "Current-boot journal does not contain the PASS completion message."
    fi
else
    warn "journalctl is unavailable."
fi

if [[ "${SHOW_FAILURE}" -eq 1 ]]; then
    echo
    echo "Failure diagnostics"
    echo "-------------------"

    if [[ -f "${FAILURE_DIAGNOSTICS}" ]]; then
        cat "${FAILURE_DIAGNOSTICS}"
    else
        echo "No failure diagnostics are available."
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
