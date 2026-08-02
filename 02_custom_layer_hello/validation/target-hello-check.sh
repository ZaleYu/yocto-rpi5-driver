#!/usr/bin/env bash

#
# Validate the zale-hello application on the Raspberry Pi 5 target.
#
# Usage on the target:
#
#   chmod +x target-hello-check.sh
#   ./target-hello-check.sh | tee target-hello-check.txt
#

set -uo pipefail

APPLICATION="/usr/bin/zale-hello"

PASS_COUNT=0
FAIL_COUNT=0

pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))
    echo "[PASS] $1"
}

fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))
    echo "[FAIL] $1"
}

echo "Zale Hello Target Validation"
echo "============================"
echo

if [[ -f "${APPLICATION}" ]]; then
    pass "${APPLICATION} exists."
else
    fail "${APPLICATION} does not exist."
fi

if [[ -x "${APPLICATION}" ]]; then
    pass "${APPLICATION} is executable."
else
    fail "${APPLICATION} is not executable."
fi

if command -v zale-hello >/dev/null 2>&1; then
    pass "zale-hello is available through PATH."
else
    fail "zale-hello is not available through PATH."
fi

if [[ -x "${APPLICATION}" ]]; then
    echo
    echo "Default output:"
    echo "---------------"

    if "${APPLICATION}"; then
        pass "Default application execution succeeded."
    else
        fail "Default application execution failed."
    fi

    echo
    echo "Version output:"
    echo "---------------"

    VERSION_OUTPUT="$("${APPLICATION}" --version 2>&1)"
    VERSION_STATUS=$?
    echo "${VERSION_OUTPUT}"

    if [[ "${VERSION_STATUS}" -eq 0 ]] &&
            grep -Fq 'zale-hello 1.0' <<< "${VERSION_OUTPUT}"; then
        pass "Application version is 1.0."
    else
        fail "Application version validation failed."
    fi

    echo
    echo "Target check output:"
    echo "--------------------"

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

echo
echo "Summary"
echo "-------"
echo
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo
    echo "Result: FAIL"
    exit 1
fi

echo
echo "Result: PASS"
exit 0
