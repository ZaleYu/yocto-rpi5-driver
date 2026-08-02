#!/usr/bin/env bash

# Remove only the workflow installed by install-github-workflow.sh.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=environment.conf
source "${SCRIPT_DIR}/environment.conf"

REPOSITORY_ROOT="$(git -C "${SCRIPT_DIR}" rev-parse --show-toplevel 2>/dev/null || true)"

if [[ -z "${REPOSITORY_ROOT}" ]]; then
    echo "ERROR: ${SCRIPT_DIR} is not inside a Git repository." >&2
    exit 1
fi

TARGET_PATH="${REPOSITORY_ROOT}/.github/workflows/${CI_WORKFLOW_INSTALL_NAME}"

if [[ -f "${TARGET_PATH}" ]]; then
    rm -f "${TARGET_PATH}"
    echo "Removed ${TARGET_PATH}"
else
    echo "Workflow is not installed: ${TARGET_PATH}"
fi
