#!/usr/bin/env bash

# Install the project-pinned kas release in an isolated pipx environment.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/environment.conf"

if ! command -v pipx >/dev/null 2>&1; then
    echo "ERROR: pipx is not installed." >&2
    echo "Install it with: sudo apt-get install pipx" >&2
    exit 1
fi

pipx install --force "kas==${KAS_VERSION}"

pipx ensurepath >/dev/null 2>&1 || true

KAS_BIN="$(command -v kas || true)"
if [[ -z "${KAS_BIN}" && -x "${HOME}/.local/bin/kas" ]]; then
    KAS_BIN="${HOME}/.local/bin/kas"
fi

if [[ -z "${KAS_BIN}" ]]; then
    echo "kas was installed, but it is not available in PATH." >&2
    echo "Start a new shell or add ${HOME}/.local/bin to PATH." >&2
    exit 1
fi

"${KAS_BIN}" --version
