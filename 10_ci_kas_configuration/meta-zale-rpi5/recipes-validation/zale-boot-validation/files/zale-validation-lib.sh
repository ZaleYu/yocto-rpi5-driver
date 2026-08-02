#!/bin/sh

#
# Shared result and logging helpers for the boot-validation framework.
#

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
VALIDATION_START_EPOCH=0

validation_timestamp()
{
    date -u '+%Y-%m-%dT%H:%M:%SZ'
}

validation_log()
{
    message="$1"
    printf '%s %s\n' "$(validation_timestamp)" "${message}" | tee -a "${LOG_FILE}"
}

validation_pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))
    validation_log "[PASS] $1"
}

validation_warn()
{
    WARN_COUNT=$((WARN_COUNT + 1))
    validation_log "[WARN] $1"
}

validation_fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))
    validation_log "[FAIL] $1"
}

validation_begin()
{
    mkdir -p "${RESULT_DIR}"
    rm -f "${READY_MARKER}"
    rm -f "${FAILURE_DIAGNOSTICS}"
    : > "${LOG_FILE}"

    VALIDATION_START_EPOCH="$(date +%s)"

    validation_log "Boot validation started."
}

validation_write_result()
{
    result="$1"
    end_epoch="$(date +%s)"
    duration_seconds=$((end_epoch - VALIDATION_START_EPOCH))
    boot_id="unknown"

    if [ -r /proc/sys/kernel/random/boot_id ]; then
        boot_id="$(cat /proc/sys/kernel/random/boot_id)"
    fi

    cat > "${RESULT_FILE}" <<RESULT_EOF
VALIDATION_NAME=zale-boot-validation
VALIDATION_VERSION=1.0
TIMESTAMP_UTC=$(validation_timestamp)
BOOT_ID=${boot_id}
IMAGE_NAME=${DETECTED_IMAGE_NAME:-unknown}
PROJECT_STAGE=${DETECTED_PROJECT_STAGE:-unknown}
TARGET_MACHINE=${DETECTED_TARGET_MACHINE:-unknown}
RESULT=${result}
PASS_COUNT=${PASS_COUNT}
WARN_COUNT=${WARN_COUNT}
FAIL_COUNT=${FAIL_COUNT}
DURATION_SECONDS=${duration_seconds}
LOG_FILE=${LOG_FILE}
FAILURE_DIAGNOSTICS=${FAILURE_DIAGNOSTICS}
RESULT_EOF
}

validation_finish()
{
    if [ "${FAIL_COUNT}" -eq 0 ]; then
        validation_write_result "PASS"

        cat > "${READY_MARKER}" <<READY_EOF
status=ready
result=PASS
result_file=${RESULT_FILE}
boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo unknown)
READY_EOF

        validation_log "Boot validation completed: PASS."
        return 0
    fi

    validation_write_result "FAIL"
    validation_log "Boot validation completed: FAIL."
    return 1
}
