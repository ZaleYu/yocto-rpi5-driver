#!/usr/bin/env bash

#
# Generate a reusable report describing the Yocto build host.
#
# Usage:
#
#   ./environment-report.sh
#
# Custom output:
#
#   ./environment-report.sh output/my-host-report.txt
#
# The report avoids recording usernames, IP addresses, SSH keys, and
# authentication information.
#

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"
DEFAULT_OUTPUT="${SCRIPT_DIR}/output/host-environment.txt"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

OUTPUT_FILE="${1:-${DEFAULT_OUTPUT}}"
OUTPUT_DIR="$(dirname "${OUTPUT_FILE}")"

mkdir -p "${OUTPUT_DIR}"

command_version()
{
    local command_name="$1"

    if ! command -v "${command_name}" >/dev/null 2>&1; then
        printf "Not installed"
        return
    fi

    case "${command_name}" in
        git)
            git --version | awk '{print $3}'
            ;;

        python3)
            python3 -c \
                'import platform; print(platform.python_version())'
            ;;

        gcc)
            gcc -dumpfullversion -dumpversion
            ;;

        make)
            make --version |
                head -n 1 |
                awk '{print $3}'
            ;;

        tar)
            tar --version |
                head -n 1 |
                awk '{print $NF}'
            ;;

        *)
            "${command_name}" --version 2>/dev/null |
                head -n 1
            ;;
    esac
}

package_status()
{
    local package_name="$1"

    if ! command -v dpkg-query >/dev/null 2>&1; then
        printf "Unknown"
        return
    fi

    if dpkg-query \
            -W \
            -f='${Status} ${Version}' \
            "${package_name}" \
            2>/dev/null |
            grep -q '^install ok installed '; then
        dpkg-query \
            -W \
            -f='Installed (${Version})' \
            "${package_name}" \
            2>/dev/null
    else
        printf "Not installed"
    fi
}

if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release
fi

OS_DESCRIPTION="${PRETTY_NAME:-Unknown}"
KERNEL_VERSION="$(uname -r)"
ARCHITECTURE="$(uname -m)"

CPU_MODEL="$(
    awk -F: '
        /^model name[[:space:]]*:/ {
            sub(/^[[:space:]]+/, "", $2)
            print $2
            exit
        }
    ' /proc/cpuinfo
)"

if [[ -z "${CPU_MODEL}" ]]; then
    CPU_MODEL="Unknown"
fi

CPU_CORES="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo Unknown)"

MEMORY_KB="$(
    awk '/^MemTotal:/ { print $2 }' /proc/meminfo
)"

MEMORY_GB="$(
    awk \
        -v memory_kb="${MEMORY_KB}" \
        'BEGIN { printf "%.1f", memory_kb / 1000000 }'
)"

REPORT_PATH="${SCRIPT_DIR}"

FREE_DISK_KB="$(
    df -Pk "${REPORT_PATH}" |
        awk 'NR == 2 { print $4 }'
)"

FREE_DISK_GB="$(
    awk \
        -v disk_kb="${FREE_DISK_KB}" \
        'BEGIN { printf "%.1f", disk_kb / 1000000 }'
)"

FILESYSTEM_TYPE="$(
    df -PT "${REPORT_PATH}" |
        awk 'NR == 2 { print $2 }'
)"

CURRENT_LOCALE="${LANG:-Unknown}"
AVAILABLE_EN_US_LOCALE="No"

if locale -a 2>/dev/null |
        grep -Eqi '^en_US\.(UTF-8|utf8)$'; then
    AVAILABLE_EN_US_LOCALE="Yes"
fi

CURRENT_UMASK="$(umask)"
REPORT_DATE="$(date --iso-8601=seconds)"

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

{
    echo "Yocto Build Host Environment Report"
    echo "==================================="
    echo
    echo "Report generated:"
    echo "    ${REPORT_DATE}"
    echo
    echo "Project:"
    echo "    ${PROJECT_NAME}"
    echo
    echo "Project ID:"
    echo "    ${PROJECT_ID}"
    echo
    echo "Yocto baseline:"
    echo "    ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_SERIES}"
    echo
    echo "Future target board:"
    echo "    ${TARGET_BOARD}"
    echo
    echo "Future target MACHINE:"
    echo "    ${TARGET_MACHINE}"
    echo
    echo
    echo "Host Operating System"
    echo "---------------------"
    echo
    echo "Distribution:"
    echo "    ${OS_DESCRIPTION}"
    echo
    echo "Kernel:"
    echo "    ${KERNEL_VERSION}"
    echo
    echo "Architecture:"
    echo "    ${ARCHITECTURE}"
    echo
    echo "Filesystem type:"
    echo "    ${FILESYSTEM_TYPE}"
    echo
    echo "Umask:"
    echo "    ${CURRENT_UMASK}"
    echo
    echo
    echo "Host Hardware"
    echo "-------------"
    echo
    echo "CPU model:"
    echo "    ${CPU_MODEL}"
    echo
    echo "Online CPU cores:"
    echo "    ${CPU_CORES}"
    echo
    echo "System memory:"
    echo "    ${MEMORY_GB} GB"
    echo
    echo "Free disk space at project path:"
    echo "    ${FREE_DISK_GB} GB"
    echo
    echo
    echo "Locale"
    echo "------"
    echo
    echo "Current LANG:"
    echo "    ${CURRENT_LOCALE}"
    echo
    echo "${REQUIRED_LOCALE} available:"
    echo "    ${AVAILABLE_EN_US_LOCALE}"
    echo
    echo
    echo "Core Tool Versions"
    echo "------------------"
    echo
    printf "Git:       %s\n" "$(command_version git)"
    printf "tar:       %s\n" "$(command_version tar)"
    printf "Python:    %s\n" "$(command_version python3)"
    printf "GCC:       %s\n" "$(command_version gcc)"
    printf "GNU Make:  %s\n" "$(command_version make)"
    echo
    echo
    echo "Project Requirement Baseline"
    echo "----------------------------"
    echo
    echo "Minimum free disk:"
    echo "    ${MIN_FREE_DISK_GB} GB"
    echo
    echo "Recommended free disk:"
    echo "    ${RECOMMENDED_FREE_DISK_GB} GB"
    echo
    echo "Minimum RAM:"
    echo "    ${MIN_RAM_GB} GB"
    echo
    echo "Recommended RAM:"
    echo "    ${RECOMMENDED_RAM_GB} GB"
    echo
    echo "Recommended CPU cores:"
    echo "    ${RECOMMENDED_CPU_CORES}"
    echo
    echo
    echo "Required Package Status"
    echo "-----------------------"
    echo

    for package_name in "${REQUIRED_PACKAGES[@]}"; do
        printf "%-24s %s\n" \
            "${package_name}" \
            "$(package_status "${package_name}")"
    done

    echo
    echo
    echo "Privacy Note"
    echo "------------"
    echo
    echo "This report intentionally excludes usernames, IP addresses,"
    echo "SSH keys, authentication tokens, and network credentials."
} > "${OUTPUT_FILE}"

echo "Environment report generated:"
echo
echo "    ${OUTPUT_FILE}"
echo
echo "Review the file before committing it to a public Git repository."
