#!/usr/bin/env bash

# Install the Stage 9 workflow into the repository-level .github/workflows
# directory. GitHub does not discover workflow files stored only inside a
# nested learning-project directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=environment.conf
source "${SCRIPT_DIR}/environment.conf"

if ! command -v git >/dev/null 2>&1; then
    echo "ERROR: git is required." >&2
    exit 1
fi

REPOSITORY_ROOT="$(git -C "${SCRIPT_DIR}" rev-parse --show-toplevel 2>/dev/null || true)"

if [[ -z "${REPOSITORY_ROOT}" ]]; then
    echo "ERROR: ${SCRIPT_DIR} is not inside a Git repository." >&2
    exit 1
fi

SOURCE_PATH="${CI_WORKFLOW_SOURCE}"
TARGET_DIR="${REPOSITORY_ROOT}/.github/workflows"
TARGET_PATH="${TARGET_DIR}/${CI_WORKFLOW_INSTALL_NAME}"

if [[ ! -f "${SOURCE_PATH}" ]]; then
    echo "ERROR: Workflow source is missing: ${SOURCE_PATH}" >&2
    exit 1
fi

mkdir -p "${TARGET_DIR}"
install -m 0644 "${SOURCE_PATH}" "${TARGET_PATH}"

echo "GitHub Actions workflow installed:"
echo "    ${TARGET_PATH}"
echo
echo "Commit this repository-level file so GitHub can discover it."
