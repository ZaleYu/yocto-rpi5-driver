#!/usr/bin/env bash

# Collect small kas and BitBake evidence files suitable for GitHub artifacts.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
PROFILE="${1:-unknown}"
PROFILE_FILE="$(ci_profile_path "${PROFILE}")"
ci_initialize_output

{
    echo "kas Yocto CI Summary"
    echo "===================="
    echo
    echo "Profile: ${PROFILE}"
    echo "Project: ${PROJECT_ID}"
    echo "kas version: $(kas --version 2>/dev/null || echo unavailable)"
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

if command -v kas >/dev/null 2>&1; then
    kas dump "${PROFILE_FILE}" \
        > "${CI_OUTPUT_DIR}/resolved-kas-${PROFILE}.yml" || true
fi

if [[ -f "${CI_CONTEXT_FILE}" ]]; then
    cp "${CI_CONTEXT_FILE}" "${CI_OUTPUT_DIR}/ci-build-context-copy.env"
fi

if [[ -d "${CI_KAS_BUILD_DIR}/conf" ]]; then
    cp "${CI_KAS_BUILD_DIR}/conf/local.conf" \
        "${CI_OUTPUT_DIR}/resolved-local.conf"
    cp "${CI_KAS_BUILD_DIR}/conf/bblayers.conf" \
        "${CI_OUTPUT_DIR}/resolved-bblayers.conf"
fi

if [[ -d "${CI_DEPLOY_DIR}" ]]; then
    find -L "${CI_DEPLOY_DIR}" -maxdepth 1 \
        \( -type f -o -type l \) -printf '%f\n' |
        sort > "${CI_OUTPUT_DIR}/deploy-artifacts.txt"

    MANIFEST="$({ find -L "${CI_DEPLOY_DIR}" -maxdepth 1 -type f \
        -name "${IMAGE_RECIPE}-${MACHINE}*.manifest" \
        -printf '%T@ %p\n' 2>/dev/null || true; } |
        sort -nr | head -n 1 |
        awk '{ $1=""; sub(/^ /, ""); print }')"

    if [[ -n "${MANIFEST}" && -f "${MANIFEST}" ]]; then
        cp "${MANIFEST}" "${CI_OUTPUT_DIR}/image.manifest"
    fi
fi

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
        echo "## Yocto kas CI"
        echo
        echo "- Profile: \`${PROFILE}\`"
        echo "- Project: \`${PROJECT_ID}\`"
        echo "- kas: \`${KAS_VERSION}\`"
        echo "- Image: \`${IMAGE_RECIPE}\`"
        echo "- Machine: \`${MACHINE}\`"
        echo "- Repositories: pinned by \`kas/kas.lock.yml\`"
    } >> "${GITHUB_STEP_SUMMARY}"
fi
