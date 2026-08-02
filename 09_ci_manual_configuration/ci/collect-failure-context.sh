#!/usr/bin/env bash

# Preserve the most useful build and runner diagnostics after a CI failure.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
PROFILE="${1:-unknown}"
ci_initialize_output

REPORT="${CI_OUTPUT_DIR}/failure-context-${PROFILE}.txt"

{
    echo "CI failure context"
    echo "=================="
    echo "Profile: ${PROFILE}"
    echo "Time: $(date --iso-8601=seconds)"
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
    echo "[Build configuration]"
    sed -n '1,240p' "${CI_BUILD_DIR}/conf/local.conf" 2>/dev/null || true
    echo
    sed -n '1,240p' "${CI_BUILD_DIR}/conf/bblayers.conf" 2>/dev/null || true
    echo
    echo "[Recent BitBake logs]"
    find "${CI_BUILD_DIR}/tmp/work" -type f \
        \( -name 'log.do_compile.*' -o -name 'log.do_install.*' -o -name 'log.do_rootfs.*' -o -name 'log.do_image_wic.*' \) \
        -printf '%T@ %p\n' 2>/dev/null |
        sort -nr | head -n 10 | cut -d' ' -f2- |
        while IFS= read -r log_file; do
            echo
            echo "----- ${log_file} -----"
            tail -n 160 "${log_file}" 2>/dev/null || true
        done
} > "${REPORT}" 2>&1

find "${CI_BUILD_DIR}/tmp/log" -type f -maxdepth 2 -print 2>/dev/null |
    sort > "${CI_OUTPUT_DIR}/bitbake-log-files.txt" || true
