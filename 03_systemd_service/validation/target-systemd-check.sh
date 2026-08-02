#!/usr/bin/env bash

#
# Validate systemd and zale-hello.service on the Raspberry Pi 5.
#
# Usage:
#
#   ./target-systemd-check.sh
#
# Optional destructive service lifecycle test:
#
#   ./target-systemd-check.sh --restart-test
#

set -uo pipefail

SERVICE_NAME="zale-hello.service"
APPLICATION="/usr/bin/zale-hello"
READY_FILE="/run/zale-hello-service.ready"
RUN_RESTART_TEST=0

usage()
{
    cat <<'USAGE'
Usage:
    ./target-systemd-check.sh [option]

Options:
    --restart-test    Stop and start the service to validate its lifecycle.
    -h, --help        Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --restart-test)
            RUN_RESTART_TEST=1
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

echo "Raspberry Pi 5 systemd Service Validation"
echo "========================================="
echo

if [[ -r /proc/1/comm ]]; then
    PID1_NAME="$(cat /proc/1/comm)"
    echo "PID 1: ${PID1_NAME}"

    if [[ "${PID1_NAME}" == "systemd" ]]; then
        pass "systemd is running as PID 1."
    else
        fail "PID 1 is ${PID1_NAME}, not systemd."
    fi
else
    fail "Cannot inspect PID 1."
fi

if ! command -v systemctl >/dev/null 2>&1; then
    fail "systemctl is not installed."
else
    pass "systemctl is available."
fi

if [[ -x "${APPLICATION}" ]]; then
    pass "${APPLICATION} exists and is executable."
else
    fail "${APPLICATION} is missing or not executable."
fi

if command -v systemctl >/dev/null 2>&1; then
    ENABLED_STATE="$(systemctl is-enabled "${SERVICE_NAME}" 2>&1)"
    ENABLED_STATUS=$?

    echo "Enabled state: ${ENABLED_STATE}"

    if [[ "${ENABLED_STATUS}" -eq 0 &&
          "${ENABLED_STATE}" == "enabled" ]]; then
        pass "${SERVICE_NAME} is enabled."
    else
        fail "${SERVICE_NAME} is not enabled."
    fi

    ACTIVE_STATE="$(systemctl is-active "${SERVICE_NAME}" 2>&1)"
    ACTIVE_STATUS=$?

    echo "Active state: ${ACTIVE_STATE}"

    if [[ "${ACTIVE_STATUS}" -eq 0 &&
          "${ACTIVE_STATE}" == "active" ]]; then
        pass "${SERVICE_NAME} is active."
    else
        fail "${SERVICE_NAME} is not active."
    fi

    echo
    echo "Resolved service properties:"
    systemctl show "${SERVICE_NAME}" \
        -p LoadState \
        -p ActiveState \
        -p SubState \
        -p Result \
        -p ExecMainCode \
        -p ExecMainStatus \
        -p FragmentPath

    LOAD_STATE="$(
        systemctl show "${SERVICE_NAME}" \
            -p LoadState \
            --value
    )"

    SUB_STATE="$(
        systemctl show "${SERVICE_NAME}" \
            -p SubState \
            --value
    )"

    RESULT_STATE="$(
        systemctl show "${SERVICE_NAME}" \
            -p Result \
            --value
    )"

    EXEC_STATUS="$(
        systemctl show "${SERVICE_NAME}" \
            -p ExecMainStatus \
            --value
    )"

    if [[ "${LOAD_STATE}" == "loaded" ]]; then
        pass "Service unit is loaded."
    else
        fail "Service LoadState is ${LOAD_STATE}."
    fi

    if [[ "${SUB_STATE}" == "exited" ]]; then
        pass "Oneshot service SubState is exited."
    else
        warn "Expected oneshot SubState exited, detected ${SUB_STATE}."
    fi

    if [[ "${RESULT_STATE}" == "success" ]]; then
        pass "Service Result is success."
    else
        fail "Service Result is ${RESULT_STATE}."
    fi

    if [[ "${EXEC_STATUS}" == "0" ]]; then
        pass "Service ExecMainStatus is zero."
    else
        fail "Service ExecMainStatus is ${EXEC_STATUS}."
    fi
fi

if [[ -f "${READY_FILE}" ]]; then
    pass "Runtime readiness marker exists."

    echo
    echo "Runtime marker:"
    echo "---------------"
    cat "${READY_FILE}"

    if grep -Fqx 'service=zale-hello.service' "${READY_FILE}" &&
            grep -Fqx 'application=zale-hello' "${READY_FILE}" &&
            grep -Fqx 'version=2.0' "${READY_FILE}" &&
            grep -Fqx 'machine=aarch64' "${READY_FILE}" &&
            grep -Fqx 'status=ready' "${READY_FILE}"; then
        pass "Runtime readiness marker content is valid."
    else
        fail "Runtime readiness marker content is invalid."
    fi
else
    fail "Runtime readiness marker does not exist."
fi

if [[ -x "${APPLICATION}" ]]; then
    echo
    echo "Application target check:"
    echo "-------------------------"

    CHECK_OUTPUT="$("${APPLICATION}" --check 2>&1)"
    CHECK_STATUS=$?
    echo "${CHECK_OUTPUT}"

    if [[ "${CHECK_STATUS}" -eq 0 ]] &&
            grep -Fq 'Machine: aarch64' <<< "${CHECK_OUTPUT}" &&
            grep -Fq 'Status: PASS' <<< "${CHECK_OUTPUT}"; then
        pass "Application target check passed."
    else
        fail "Application target check failed."
    fi
fi

if command -v journalctl >/dev/null 2>&1; then
    pass "journalctl is available."

    echo
    echo "Current-boot service journal:"
    echo "-----------------------------"
    journalctl -b -u "${SERVICE_NAME}" --no-pager || true

    if journalctl -b -u "${SERVICE_NAME}" --no-pager 2>/dev/null |
            grep -Fq 'Zale Hello systemd service started.'; then
        pass "Journal contains the expected startup message."
    else
        warn "Expected startup message was not found in the journal."
    fi
else
    warn "journalctl is not installed."
fi

if [[ "${RUN_RESTART_TEST}" -eq 1 ]]; then
    echo
    echo "Service lifecycle test"
    echo "----------------------"

    if [[ "$(id -u)" -ne 0 ]]; then
        fail "The restart test must run as root."
    elif ! command -v systemctl >/dev/null 2>&1; then
        fail "The restart test requires systemctl."
    else
        if systemctl stop "${SERVICE_NAME}"; then
            pass "systemctl stop succeeded."
        else
            fail "systemctl stop failed."
        fi

        if [[ ! -e "${READY_FILE}" ]]; then
            pass "ExecStop removed the runtime marker."
        else
            fail "Runtime marker still exists after service stop."
        fi

        if systemctl start "${SERVICE_NAME}"; then
            pass "systemctl start succeeded."
        else
            fail "systemctl start failed."
        fi

        if systemctl is-active --quiet "${SERVICE_NAME}"; then
            pass "Service is active after restart test."
        else
            fail "Service is not active after restart test."
        fi

        if [[ -f "${READY_FILE}" ]] &&
                grep -Fqx 'status=ready' "${READY_FILE}"; then
            pass "ExecStart recreated the runtime marker."
        else
            fail "Runtime marker was not recreated after service start."
        fi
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
