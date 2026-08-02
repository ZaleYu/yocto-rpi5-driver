#!/usr/bin/env bash

# Collect small CI evidence files suitable for GitHub workflow artifacts.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
PROFILE="${1:-unknown}"
ci_initialize_output

{
    echo "Manual Yocto CI Summary"
    echo "======================="
    echo
    echo "Profile: ${PROFILE}"
    echo "Project: ${PROJECT_ID}"
    echo "Runner: ${RUNNER_NAME:-local}"
    echo "Runner OS: ${RUNNER_OS:-$(uname -s)}"
    echo "Runner architecture: ${RUNNER_ARCH:-$(uname -m)}"
    echo "GitHub run: ${GITHUB_RUN_ID:-local}"
    echo "Git commit: ${GITHUB_SHA:-unknown}"
    echo "Generated: $(date --iso-8601=seconds)"
    echo
    df -h
    echo
    free -h || true
} > "${CI_OUTPUT_DIR}/ci-summary.txt"

if [[ -f "${CI_CONTEXT_FILE}" ]]; then
    cp "${CI_CONTEXT_FILE}" "${CI_OUTPUT_DIR}/ci-build-context-copy.env"
fi

if [[ -d "${CI_BUILD_DIR}/conf" ]]; then
    cp "${CI_BUILD_DIR}/conf/local.conf" "${CI_OUTPUT_DIR}/resolved-local.conf"
    cp "${CI_BUILD_DIR}/conf/bblayers.conf" "${CI_OUTPUT_DIR}/resolved-bblayers.conf"
fi

if [[ -d "${DEPLOY_DIR}" ]]; then
    find -L "${DEPLOY_DIR}" -maxdepth 1 \( -type f -o -type l \) -printf '%f\n' |
        sort > "${CI_OUTPUT_DIR}/deploy-artifacts.txt"

    MANIFEST="$({ find -L "${DEPLOY_DIR}" -maxdepth 1 -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" -printf '%T@ %p\n' 2>/dev/null || true; } |
        sort -nr | head -n 1 | awk '{ $1=""; sub(/^ /, ""); print }')"

    if [[ -n "${MANIFEST}" && -f "${MANIFEST}" ]]; then
        cp "${MANIFEST}" "${CI_OUTPUT_DIR}/image.manifest"
    fi
fi

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
        echo "## Yocto manual CI"
        echo
        echo "- Profile: \`${PROFILE}\`"
        echo "- Project: \`${PROJECT_ID}\`"
        echo "- Image: \`${IMAGE_RECIPE}\`"
        echo "- Machine: \`${MACHINE}\`"
        echo "- Evidence artifact: uploaded by the final workflow step"
    } >> "${GITHUB_STEP_SUMMARY}"
fi
