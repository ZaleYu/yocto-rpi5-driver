#!/usr/bin/env bash

# Build the selected kas profile.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"

PROFILE="${CI_BUILD_PROFILE:-metadata}"
PROFILE_FILE="$(ci_profile_path "${PROFILE}")"

case "${PROFILE}" in
    metadata)
        ci_log "metadata profile does not compile targets."
        ;;
    components|full-image)
        ci_log "Building kas profile: ${PROFILE}"
        kas build "${PROFILE_FILE}"
        ;;
    *)
        ci_die "Unsupported profile: ${PROFILE}"
        ;;
esac
