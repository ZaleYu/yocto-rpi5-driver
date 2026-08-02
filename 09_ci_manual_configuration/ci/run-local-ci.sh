#!/usr/bin/env bash

# Run the same manual CI sequence from an Ubuntu VM or a self-hosted runner.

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

"${SCRIPT_DIR}/install-host-dependencies.sh" --check-only
"${SCRIPT_DIR}/run-static-validation.sh"
"${SCRIPT_DIR}/prepare-manual-workspace.sh"
"${SCRIPT_DIR}/run-metadata-validation.sh"

if [[ "${PROFILE}" != "metadata" ]]; then
    "${SCRIPT_DIR}/run-selected-build.sh"
fi

"${SCRIPT_DIR}/collect-ci-evidence.sh" "${PROFILE}"
