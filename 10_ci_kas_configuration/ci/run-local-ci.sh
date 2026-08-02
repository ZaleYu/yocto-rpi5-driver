#!/usr/bin/env bash

# Reproduce the GitHub Actions kas CI flow from an Ubuntu VM.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="${1:-metadata}"

case "${PROFILE}" in
    metadata|components|full-image)
        ;;
    *)
        echo "Usage: $0 [metadata|components|full-image]" >&2
        exit 1
        ;;
esac

export CI_BUILD_PROFILE="${PROFILE}"

"${SCRIPT_DIR}/run-static-validation.sh"
"${SCRIPT_DIR}/prepare-kas-workspace.sh"
"${SCRIPT_DIR}/run-metadata-validation.sh"
"${SCRIPT_DIR}/run-selected-build.sh"
"${SCRIPT_DIR}/collect-ci-evidence.sh" "${PROFILE}"
