#!/usr/bin/env bash

# Install the maintained Stage 10 workflow source into the Git repository root.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/environment.conf"

REPOSITORY_ROOT="$(git -C "${SCRIPT_DIR}" rev-parse --show-toplevel 2>/dev/null)" || {
    echo "ERROR: The project must be inside a Git repository." >&2
    exit 1
}

TARGET_DIR="${REPOSITORY_ROOT}/.github/workflows"
TARGET_PATH="${TARGET_DIR}/${CI_WORKFLOW_INSTALL_NAME}"

mkdir -p "${TARGET_DIR}"
install -m 0644 "${CI_WORKFLOW_SOURCE}" "${TARGET_PATH}"

echo "Installed workflow:"
echo "    ${TARGET_PATH}"
