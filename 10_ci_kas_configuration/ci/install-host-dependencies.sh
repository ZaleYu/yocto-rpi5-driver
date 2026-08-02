#!/usr/bin/env bash

# Install or verify Ubuntu packages and the project-pinned kas release.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
PACKAGE_FILE="${SCRIPT_DIR}/config/ubuntu-24.04-packages.txt"
CHECK_ONLY=0

source "${PROJECT_DIR}/environment.conf"

if [[ "${1:-}" == "--check-only" ]]; then
    CHECK_ONLY=1
elif [[ $# -gt 0 ]]; then
    echo "Usage: $0 [--check-only]" >&2
    exit 1
fi

mapfile -t PACKAGES < <(grep -Ev '^[[:space:]]*(#|$)' "${PACKAGE_FILE}")
MISSING=()

for package_name in "${PACKAGES[@]}"; do
    if ! dpkg-query -W -f='${Status}' "${package_name}" 2>/dev/null |
            grep -q '^install ok installed$'; then
        MISSING+=("${package_name}")
    fi
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "Missing packages: ${MISSING[*]}"

    if [[ ${CHECK_ONLY} -eq 1 ]]; then
        exit 1
    fi

    sudo apt-get update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
        --no-install-recommends "${MISSING[@]}"
fi

if ! locale -a | grep -Eqi '^en_US\.utf-?8$'; then
    if [[ ${CHECK_ONLY} -eq 1 ]]; then
        echo "ERROR: en_US.UTF-8 locale is unavailable." >&2
        exit 1
    fi

    echo 'en_US.UTF-8 UTF-8' | sudo tee -a /etc/locale.gen >/dev/null
    sudo locale-gen en_US.UTF-8
fi

export PATH="${HOME}/.local/bin:${PATH}"

if [[ -n "${GITHUB_PATH:-}" ]]; then
    echo "${HOME}/.local/bin" >> "${GITHUB_PATH}"
fi

if [[ ${CHECK_ONLY} -eq 1 ]]; then
    command -v kas >/dev/null 2>&1 || {
        echo "ERROR: kas is not installed." >&2
        exit 1
    }

    kas --version | grep -Fq "${KAS_VERSION}" || {
        echo "ERROR: Expected kas ${KAS_VERSION}." >&2
        kas --version >&2 || true
        exit 1
    }
else
    if pipx list --short 2>/dev/null | grep -Eq '^kas([[:space:]]|$)'; then
        pipx upgrade --install "kas==${KAS_VERSION}"
    else
        pipx install "kas==${KAS_VERSION}"
    fi
fi

export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

kas --version
locale
