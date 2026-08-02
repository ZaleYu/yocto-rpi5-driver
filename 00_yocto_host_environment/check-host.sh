#!/usr/bin/env bash

#
# Validate whether the current Linux host is suitable for the Yocto
# Raspberry Pi 5 learning projects.
#
# Usage:
#
#   ./check-host.sh
#
# Check a specific future Yocto workspace:
#
#   ./check-host.sh ~/yocto-workspace
#
# Exit status:
#
#   0 = no required check failed
#   1 = one or more required checks failed
#

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

CHECK_PATH="${1:-${SCRIPT_DIR}}"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

if [[ -t 1 ]]; then
    COLOR_GREEN='\033[0;32m'
    COLOR_YELLOW='\033[0;33m'
    COLOR_RED='\033[0;31m'
    COLOR_RESET='\033[0m'
else
    COLOR_GREEN=''
    COLOR_YELLOW=''
    COLOR_RED=''
    COLOR_RESET=''
fi

print_pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))

    printf "%b[PASS]%b %s\n" \
        "${COLOR_GREEN}" \
        "${COLOR_RESET}" \
        "$1"
}

print_warn()
{
    WARN_COUNT=$((WARN_COUNT + 1))

    printf "%b[WARN]%b %s\n" \
        "${COLOR_YELLOW}" \
        "${COLOR_RESET}" \
        "$1"
}

print_fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))

    printf "%b[FAIL]%b %s\n" \
        "${COLOR_RED}" \
        "${COLOR_RESET}" \
        "$1"
}

version_ge()
{
    local current="$1"
    local required="$2"
    local first

    first="$(
        printf '%s\n%s\n' "${required}" "${current}" |
            sort -V |
            head -n 1
    )"

    [[ "${first}" == "${required}" ]]
}

array_contains()
{
    local expected="$1"
    shift

    local item

    for item in "$@"; do
        if [[ "${item}" == "${expected}" ]]; then
            return 0
        fi
    done

    return 1
}

check_command()
{
    local command_name="$1"
    local package_name="$2"

    if command -v "${command_name}" >/dev/null 2>&1; then
        print_pass \
            "Required command '${command_name}' is available."
    else
        print_fail \
            "Required command '${command_name}' is missing; install package '${package_name}'."
    fi
}

check_version()
{
    local label="$1"
    local current="$2"
    local required="$3"

    if version_ge "${current}" "${required}"; then
        print_pass \
            "${label} version ${current} satisfies minimum ${required}."
    else
        print_fail \
            "${label} version ${current} is older than required ${required}."
    fi
}

echo "============================================================"
echo "Yocto Build Host Validation"
echo "============================================================"
echo
echo "Project:       ${PROJECT_NAME}"
echo "Project ID:    ${PROJECT_ID}"
echo "Yocto release: ${YOCTO_RELEASE_NAME} ${YOCTO_RELEASE_SERIES}"
echo "Target board:  ${TARGET_BOARD}"
echo "Check path:    ${CHECK_PATH}"
echo

#
# Basic host and user checks.
#

if [[ "$(uname -s)" == "Linux" ]]; then
    print_pass "Host operating system is Linux."
else
    print_fail "Yocto builds require a Linux build environment."
fi

if [[ "$(id -u)" -ne 0 ]]; then
    print_pass "Validation is running as a normal user."
else
    print_warn \
        "Validation is running as root; normal-user Yocto builds are recommended."
fi

#
# Distribution validation.
#

if [[ -f /etc/os-release ]]; then
    # shellcheck disable=SC1091
    source /etc/os-release

    DISTRO_ID="${ID:-unknown}"
    DISTRO_VERSION="${VERSION_ID:-unknown}"
    DISTRO_NAME="${PRETTY_NAME:-${DISTRO_ID} ${DISTRO_VERSION}}"

    if [[ "${DISTRO_ID}" == "ubuntu" ]] &&
            array_contains \
                "${DISTRO_VERSION}" \
                "${SUPPORTED_UBUNTU_VERSIONS[@]}"; then
        print_pass \
            "Supported Ubuntu build host detected: ${DISTRO_NAME}."
    elif [[ "${DISTRO_ID}" == "debian" ]] &&
            array_contains \
                "${DISTRO_VERSION}" \
                "${SUPPORTED_DEBIAN_VERSIONS[@]}"; then
        print_pass \
            "Supported Debian build host detected: ${DISTRO_NAME}."
    else
        print_warn \
            "Host distribution is ${DISTRO_NAME}; this project is validated for supported Ubuntu and Debian releases."
    fi
else
    print_warn "Cannot read /etc/os-release."
fi

#
# Required command checks.
#

check_command chrpath chrpath
check_command cpio cpio
check_command diffstat diffstat
check_command file file
check_command gawk gawk
check_command git git
check_command ping iputils-ping
check_command lz4 liblz4-tool
check_command makeinfo texinfo
check_command socat socat
check_command unzip unzip
check_command wget wget
check_command xz xz-utils
check_command zstd zstd
check_command tar tar
check_command gcc gcc
check_command make make
check_command python3 python3

#
# Required tool-version checks.
#

if command -v git >/dev/null 2>&1; then
    GIT_VERSION="$(git --version | awk '{print $3}')"

    check_version \
        "Git" \
        "${GIT_VERSION}" \
        "${MIN_GIT_VERSION}"
fi

if command -v tar >/dev/null 2>&1; then
    TAR_VERSION="$(tar --version | head -n 1 | awk '{print $NF}')"

    check_version \
        "tar" \
        "${TAR_VERSION}" \
        "${MIN_TAR_VERSION}"
fi

if command -v python3 >/dev/null 2>&1; then
    PYTHON_VERSION="$(
        python3 -c \
            'import platform; print(platform.python_version())'
    )"

    check_version \
        "Python" \
        "${PYTHON_VERSION}" \
        "${MIN_PYTHON_VERSION}"
fi

if command -v gcc >/dev/null 2>&1; then
    GCC_VERSION="$(gcc -dumpfullversion -dumpversion)"

    check_version \
        "GCC" \
        "${GCC_VERSION}" \
        "${MIN_GCC_VERSION}"
fi

if command -v make >/dev/null 2>&1; then
    MAKE_VERSION="$(
        make --version |
            head -n 1 |
            awk '{print $3}'
    )"

    check_version \
        "GNU Make" \
        "${MAKE_VERSION}" \
        "${MIN_MAKE_VERSION}"
fi

#
# Python module checks.
#

if command -v python3 >/dev/null 2>&1; then
    if python3 -c \
            'import git, jinja2, pexpect, subunit' \
            >/dev/null 2>&1; then
        print_pass \
            "Required Python modules are available."
    else
        print_fail \
            "One or more Python modules are missing: git, jinja2, pexpect, or subunit."
    fi
fi

#
# Locale validation.
#

if locale -a 2>/dev/null |
        grep -Eqi '^en_US\.(UTF-8|utf8)$'; then
    print_pass \
        "${REQUIRED_LOCALE} locale is available."
else
    print_fail \
        "${REQUIRED_LOCALE} locale is not available."
fi

#
# Workspace path validation.
#

if [[ -e "${CHECK_PATH}" ]]; then
    if [[ -d "${CHECK_PATH}" ]]; then
        print_pass \
            "Workspace check path exists."
    else
        print_fail \
            "Workspace check path is not a directory: ${CHECK_PATH}"
    fi
else
    if mkdir -p "${CHECK_PATH}" 2>/dev/null; then
        print_pass \
            "Workspace check path was created successfully."
    else
        print_fail \
            "Cannot create workspace check path: ${CHECK_PATH}"
    fi
fi

#
# Free disk-space validation.
#
# df reports blocks in KiB when -P and -k are used.
# The result is converted to decimal gigabytes.
#

if [[ -d "${CHECK_PATH}" ]]; then
    FREE_DISK_KB="$(
        df -Pk "${CHECK_PATH}" |
            awk 'NR == 2 { print $4 }'
    )"

    FREE_DISK_GB=$((FREE_DISK_KB / 1000000))

    if (( FREE_DISK_GB >= RECOMMENDED_FREE_DISK_GB )); then
        print_pass \
            "Free disk space is ${FREE_DISK_GB} GB; recommended target is satisfied."
    elif (( FREE_DISK_GB >= MIN_FREE_DISK_GB )); then
        print_warn \
            "Free disk space is ${FREE_DISK_GB} GB; minimum is satisfied, but ${RECOMMENDED_FREE_DISK_GB} GB is recommended."
    else
        print_fail \
            "Free disk space is ${FREE_DISK_GB} GB; at least ${MIN_FREE_DISK_GB} GB is required."
    fi
fi

#
# Filesystem-type validation.
#

if [[ -d "${CHECK_PATH}" ]]; then
    FILESYSTEM_TYPE="$(
        df -PT "${CHECK_PATH}" |
            awk 'NR == 2 { print $2 }'
    )"

    case "${FILESYSTEM_TYPE}" in
        drvfs|vfat|msdos|ntfs|ntfs3|fuseblk|cifs|9p|vboxsf|fuse.*)
            print_warn \
                "Workspace filesystem is '${FILESYSTEM_TYPE}'; a native Linux filesystem such as ext4 is recommended."
            ;;

        *)
            print_pass \
                "Workspace filesystem type is ${FILESYSTEM_TYPE}."
            ;;
    esac
fi

#
# Case-sensitivity validation.
#
# Yocto metadata and source trees can contain names that differ only by case.
#

if [[ -d "${CHECK_PATH}" && -w "${CHECK_PATH}" ]]; then
    CASE_TEST_DIR="${CHECK_PATH}/.yocto-case-test-$$"

    if mkdir "${CASE_TEST_DIR}" 2>/dev/null; then
        touch "${CASE_TEST_DIR}/yocto_case_test"
        touch "${CASE_TEST_DIR}/YOCTO_CASE_TEST"

        CASE_FILE_COUNT="$(
            find "${CASE_TEST_DIR}" \
                -maxdepth 1 \
                -type f |
                wc -l
        )"

        rm -rf "${CASE_TEST_DIR}"

        if [[ "${CASE_FILE_COUNT}" -eq 2 ]]; then
            print_pass \
                "Workspace filesystem is case-sensitive."
        else
            print_fail \
                "Workspace filesystem is not case-sensitive."
        fi
    else
        print_fail \
            "Cannot create a temporary file in ${CHECK_PATH}."
    fi
else
    print_fail \
        "Workspace path is not writable: ${CHECK_PATH}"
fi

#
# System memory validation.
#
# MemTotal is expressed in KiB. The result is converted to decimal GB.
#

MEMORY_KB="$(
    awk '/^MemTotal:/ { print $2 }' /proc/meminfo
)"

MEMORY_GB=$((MEMORY_KB / 1000000))

if (( MEMORY_GB >= RECOMMENDED_RAM_GB )); then
    print_pass \
        "System memory is approximately ${MEMORY_GB} GB; recommended target is satisfied."
elif (( MEMORY_GB >= MIN_RAM_GB )); then
    print_warn \
        "System memory is approximately ${MEMORY_GB} GB; minimum is satisfied, but ${RECOMMENDED_RAM_GB} GB is recommended."
else
    print_fail \
        "System memory is approximately ${MEMORY_GB} GB; at least ${MIN_RAM_GB} GB is required."
fi

#
# CPU-core validation.
#

CPU_CORES="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)"

if (( CPU_CORES >= RECOMMENDED_CPU_CORES )); then
    print_pass \
        "Available CPU cores: ${CPU_CORES}."
elif (( CPU_CORES >= 4 )); then
    print_warn \
        "Available CPU cores: ${CPU_CORES}; ${RECOMMENDED_CPU_CORES} cores are recommended."
else
    print_warn \
        "Only ${CPU_CORES} CPU core(s) are available; builds may be very slow."
fi

#
# Umask validation.
#

CURRENT_UMASK="$(umask)"

if [[ "${CURRENT_UMASK}" == "0000" ||
      "${CURRENT_UMASK}" == "000" ]]; then
    print_fail \
        "Current umask is ${CURRENT_UMASK}; this is too permissive."
else
    print_pass \
        "Current umask is ${CURRENT_UMASK}."
fi

echo
echo "============================================================"
echo "Validation Summary"
echo "============================================================"
echo
echo "PASS: ${PASS_COUNT}"
echo "WARN: ${WARN_COUNT}"
echo "FAIL: ${FAIL_COUNT}"
echo

if (( FAIL_COUNT > 0 )); then
    printf "%bResult: FAIL%b\n" \
        "${COLOR_RED}" \
        "${COLOR_RESET}"

    echo
    echo "Fix the failed checks before starting the Yocto image build."
    exit 1
fi

if (( WARN_COUNT > 0 )); then
    printf "%bResult: PASS WITH WARNINGS%b\n" \
        "${COLOR_YELLOW}" \
        "${COLOR_RESET}"

    echo
    echo "The host satisfies the required checks, but review the warnings."
    exit 0
fi

printf "%bResult: PASS%b\n" \
    "${COLOR_GREEN}" \
    "${COLOR_RESET}"

echo
echo "The host is ready for the next Yocto learning project."
exit 0
