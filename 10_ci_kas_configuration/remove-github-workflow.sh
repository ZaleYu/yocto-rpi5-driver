#!/usr/bin/env bash

# Remove the installed Stage 10 workflow from the Git repository root.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/environment.conf"

REPOSITORY_ROOT="$(git -C "${SCRIPT_DIR}" rev-parse --show-toplevel 2>/dev/null)" || {
    echo "ERROR: The project must be inside a Git repository." >&2
    exit 1
}

TARGET_PATH="${REPOSITORY_ROOT}/.github/workflows/${CI_WORKFLOW_INSTALL_NAME}"

if [[ -f "${TARGET_PATH}" ]]; then
    rm -f "${TARGET_PATH}"
    echo "Removed ${TARGET_PATH}"
else
    echo "Workflow is not installed: ${TARGET_PATH}"
fi
