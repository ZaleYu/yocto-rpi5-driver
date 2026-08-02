#!/usr/bin/env bash

# Preserve kas, runner, and recent BitBake diagnostics after a CI failure.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
PROFILE="${1:-unknown}"
ci_initialize_output

REPORT="${CI_OUTPUT_DIR}/failure-context-${PROFILE}.txt"

{
    echo "kas CI failure context"
    echo "======================"
    echo "Profile: ${PROFILE}"
    echo "Time: $(date --iso-8601=seconds)"
    echo
    echo "[kas version]"
    kas --version 2>&1 || true
    echo
    echo "[Disk]"
    df -h
    echo
    echo "[Memory]"
    free -h || true
    echo
    echo "[Git status]"
    git -C "${PROJECT_DIR}" status --short || true
    echo
    echo "[kas lockfile]"
    sed -n '1,240p' "${KAS_LOCK_FILE}" 2>/dev/null || true
    echo
    echo "[Generated local.conf]"
    sed -n '1,260p' "${CI_KAS_BUILD_DIR}/conf/local.conf" 2>/dev/null || true
    echo
    echo "[Generated bblayers.conf]"
    sed -n '1,260p' "${CI_KAS_BUILD_DIR}/conf/bblayers.conf" 2>/dev/null || true
    echo
    echo "[Recent BitBake logs]"
    find "${CI_KAS_BUILD_DIR}/tmp/work" -type f \
        \( -name 'log.do_compile.*' -o \
           -name 'log.do_install.*' -o \
           -name 'log.do_rootfs.*' -o \
           -name 'log.do_image_wic.*' \) \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 10 | cut -d' ' -f2- |
        while IFS= read -r log_file; do
            echo
            echo "----- ${log_file} -----"
            tail -n 160 "${log_file}" 2>/dev/null || true
        done
} > "${REPORT}" 2>&1

find "${CI_KAS_BUILD_DIR}/tmp/log" -maxdepth 2 -type f -print \
    2>/dev/null | sort > "${CI_OUTPUT_DIR}/bitbake-log-files.txt" || true
