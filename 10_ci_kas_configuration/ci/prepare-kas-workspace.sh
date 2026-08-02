#!/usr/bin/env bash

# Let kas create the source checkouts and BitBake configuration for the selected
# CI profile. No manual git clone, oe-init-build-env, or bitbake-layers command
# is used here.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"

PROFILE="${CI_BUILD_PROFILE:-metadata}"
PROFILE_FILE="$(ci_profile_path "${PROFILE}")"
CLEAN_REQUEST="${CI_CLEAN_SHARED_STATE:-false}"

ci_require_command kas
ci_require_command git
ci_initialize_output

if [[ "${CLEAN_REQUEST}" == "true" ]]; then
    ci_log "Removing project-specific kas Build Directory."
    rm -rf "${CI_KAS_BUILD_DIR}"
    mkdir -p "${CI_KAS_BUILD_DIR}"
fi

ci_log "Checking out repositories and generating BitBake configuration."
kas checkout "${PROFILE_FILE}"

kas dump "${PROFILE_FILE}" \
    > "${CI_OUTPUT_DIR}/resolved-kas-${PROFILE}.yml"

ci_write_context

ci_log "kas workspace prepared."
ci_log "KAS_WORK_DIR=${CI_KAS_WORK_DIR}"
ci_log "KAS_BUILD_DIR=${CI_KAS_BUILD_DIR}"
