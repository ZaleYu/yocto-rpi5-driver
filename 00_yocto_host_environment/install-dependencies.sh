#!/usr/bin/env bash

#
# Install the packages required by the Yocto Project on an Ubuntu or Debian
# build host.
#
# Usage:
#
#   ./install-dependencies.sh
#
# Skip apt package-index update:
#
#   ./install-dependencies.sh --no-update
#
# This script is intentionally limited to APT-based distributions.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

RUN_APT_UPDATE=1

usage()
{
    cat <<'EOF'
Usage:
    ./install-dependencies.sh [option]

Options:
    --no-update    Skip apt-get update.
    -h, --help     Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-update)
            RUN_APT_UPDATE=0
            shift
            ;;

        -h|--help)
            usage
            exit 0
            ;;

        *)
            echo "ERROR: Unknown option: $1" >&2
            usage
            exit 1
            ;;
    esac
done

if [[ "$(id -u)" -eq 0 ]]; then
    echo "ERROR: Run this script as a normal user, not directly as root." >&2
    echo "The script will use sudo when elevated privileges are required." >&2
    exit 1
fi

if ! command -v apt-get >/dev/null 2>&1; then
    echo "ERROR: apt-get was not found." >&2
    echo "This script supports Ubuntu and Debian build hosts only." >&2
    exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
    echo "ERROR: sudo was not found." >&2
    exit 1
fi

REQUIRED_PACKAGES=(
    build-essential
    chrpath
    cpio
    debianutils
    diffstat
    file
    gawk
    gcc
    git
    iputils-ping
    libacl1
    liblz4-tool
    locales
    python3
    python3-git
    python3-jinja2
    python3-pexpect
    python3-pip
    python3-subunit
    socat
    texinfo
    unzip
    wget
    xz-utils
    zstd
)

echo "============================================================"
echo "Yocto Build Host Dependency Installation"
echo "============================================================"
echo
echo "Project:       ${PROJECT_NAME}"
echo "Yocto release: ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_SERIES}"
echo

if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release

    echo "Detected host: ${PRETTY_NAME:-${ID:-unknown}}"
    echo
fi

if [[ "${RUN_APT_UPDATE}" -eq 1 ]]; then
    echo "Updating the APT package index..."
    sudo apt-get update
    echo
else
    echo "Skipping apt-get update."
    echo
fi

echo "Installing required Yocto build-host packages..."
echo

sudo DEBIAN_FRONTEND=noninteractive \
    apt-get install -y "${REQUIRED_PACKAGES[@]}"

echo
echo "Checking the ${REQUIRED_LOCALE} locale..."

if locale -a 2>/dev/null |
        grep -Eqi '^en_US\.(UTF-8|utf8)$'; then
    echo "${REQUIRED_LOCALE} is already available."
else
    echo "${REQUIRED_LOCALE} is not currently available."
    echo "Enabling it now..."

    if grep -Eq '^[#[:space:]]*en_US\.UTF-8[[:space:]]+UTF-8' \
            /etc/locale.gen; then
        sudo sed -i \
            's/^[#[:space:]]*en_US\.UTF-8[[:space:]]\+UTF-8/en_US.UTF-8 UTF-8/' \
            /etc/locale.gen
    else
        echo "en_US.UTF-8 UTF-8" |
            sudo tee -a /etc/locale.gen >/dev/null
    fi

    sudo locale-gen en_US.UTF-8
fi

echo
echo "============================================================"
echo "Dependency installation completed."
echo "============================================================"
echo
echo "Next step:"
echo
echo "    ./check-host.sh"
echo
