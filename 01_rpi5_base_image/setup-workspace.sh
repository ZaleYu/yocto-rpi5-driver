#!/usr/bin/env bash

#
# Prepare the source repositories and BitBake build directory used by the
# Raspberry Pi 5 base-image project.
#
# Usage:
#
#   ./setup-workspace.sh
#
# Update existing source repositories to the configured refs:
#
#   ./setup-workspace.sh --update-sources
#
# The script keeps large external repositories and build output outside the
# Git learning repository under ~/yocto-workspace by default.
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"
LOCAL_CONF_FRAGMENT="${SCRIPT_DIR}/config/local.conf.fragment"
OUTPUT_DIR="${SCRIPT_DIR}/validation/output"
UPDATE_SOURCES=0

usage()
{
    cat <<'USAGE'
Usage:
    ./setup-workspace.sh [option]

Options:
    --update-sources    Fetch configured refs and update existing source trees.
    -h, --help          Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --update-sources)
            UPDATE_SOURCES=1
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

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

if [[ "${YOCTO_WORKSPACE}" =~ [[:space:]] ]]; then
    echo "ERROR: Yocto workspace paths must not contain spaces:" >&2
    echo "       ${YOCTO_WORKSPACE}" >&2
    exit 1
fi

for command_name in git python3; do
    if ! command -v "${command_name}" >/dev/null 2>&1; then
        echo "ERROR: Required command is missing: ${command_name}" >&2
        echo "Run the 00_yocto_host_environment project first." >&2
        exit 1
    fi
done

if command -v dpkg-query >/dev/null 2>&1; then
    if ! dpkg-query -W -f='${Status}' libcrypt-dev 2>/dev/null |
            grep -q '^install ok installed$'; then
        echo "ERROR: Ubuntu/Debian package libcrypt-dev is missing." >&2
        echo "Install it with:" >&2
        echo "    sudo apt-get install libcrypt-dev" >&2
        exit 1
    fi
fi

mkdir -p \
    "${SOURCES_DIR}" \
    "${BUILDS_DIR}" \
    "${DOWNLOADS_DIR}" \
    "${SSTATE_DIR}" \
    "${OUTPUT_DIR}"

resolve_ref()
{
    local repo_dir="$1"
    local ref="$2"

    if git -C "${repo_dir}" show-ref --verify --quiet "refs/tags/${ref}"; then
        printf 'refs/tags/%s\n' "${ref}"
        return 0
    fi

    if git -C "${repo_dir}" show-ref --verify --quiet \
            "refs/remotes/origin/${ref}"; then
        printf 'refs/remotes/origin/%s\n' "${ref}"
        return 0
    fi

    if git -C "${repo_dir}" rev-parse --verify --quiet \
            "${ref}^{commit}" >/dev/null; then
        printf '%s\n' "${ref}"
        return 0
    fi

    return 1
}

prepare_repository()
{
    local name="$1"
    local url="$2"
    local ref="$3"
    local repo_dir="$4"
    local resolved_ref

    echo
    echo "Preparing ${name}..."

    if [[ ! -d "${repo_dir}/.git" ]]; then
        echo "Cloning ${url}"
        git clone "${url}" "${repo_dir}"
        UPDATE_REPOSITORY=1
    else
        UPDATE_REPOSITORY="${UPDATE_SOURCES}"

        if [[ -n "$(git -C "${repo_dir}" status --porcelain)" ]]; then
            echo "ERROR: ${repo_dir} contains uncommitted changes." >&2
            echo "Commit, stash, or discard them before continuing." >&2
            exit 1
        fi
    fi

    if [[ "${UPDATE_REPOSITORY}" -eq 1 ]]; then
        echo "Fetching refs from origin..."
        git -C "${repo_dir}" fetch --tags --prune origin

        if ! resolved_ref="$(resolve_ref "${repo_dir}" "${ref}")"; then
            echo "ERROR: Cannot resolve ref '${ref}' in ${repo_dir}" >&2
            exit 1
        fi

        git -C "${repo_dir}" checkout --detach "${resolved_ref}"
    else
        echo "Keeping existing source revision."
    fi

    echo "Revision: $(git -C "${repo_dir}" rev-parse HEAD)"
    echo "Description: $(git -C "${repo_dir}" describe --tags --always --dirty)"
}

prepare_repository \
    "Poky" \
    "${POKY_URL}" \
    "${POKY_REF}" \
    "${POKY_DIR}"

prepare_repository \
    "meta-raspberrypi" \
    "${META_RASPBERRYPI_URL}" \
    "${META_RASPBERRYPI_REF}" \
    "${META_RASPBERRYPI_DIR}"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ]]; then
    echo "ERROR: oe-init-build-env was not found in ${POKY_DIR}" >&2
    exit 1
fi

if [[ ! -f "${LOCAL_CONF_FRAGMENT}" ]]; then
    echo "ERROR: Cannot find ${LOCAL_CONF_FRAGMENT}" >&2
    exit 1
fi

echo
echo "Initializing BitBake build directory..."

# oe-init-build-env changes the current working directory to BUILD_DIR.
# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

if ! bitbake-layers show-layers 2>/dev/null |
        grep -Fq "${META_RASPBERRYPI_DIR}"; then
    echo "Adding meta-raspberrypi to bblayers.conf..."
    bitbake-layers add-layer "${META_RASPBERRYPI_DIR}"
else
    echo "meta-raspberrypi is already present in bblayers.conf."
fi

LOCAL_CONF="${BUILD_DIR}/conf/local.conf"
BEGIN_MARKER="# BEGIN ZALE RPI5 BASE IMAGE"
END_MARKER="# END ZALE RPI5 BASE IMAGE"

if [[ ! -f "${LOCAL_CONF}" ]]; then
    echo "ERROR: local.conf was not created in ${BUILD_DIR}/conf" >&2
    exit 1
fi

sed -i \
    "/^${BEGIN_MARKER}$/,/^${END_MARKER}$/d" \
    "${LOCAL_CONF}"

{
    echo
    echo "${BEGIN_MARKER}"
    cat "${LOCAL_CONF_FRAGMENT}"
    echo
    printf 'DL_DIR = "%s"\n' "${DOWNLOADS_DIR}"
    printf 'SSTATE_DIR = "%s"\n' "${SSTATE_DIR}"
    echo "${END_MARKER}"
} >> "${LOCAL_CONF}"

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "GENERATED_AT=$(date --iso-8601=seconds)"
    echo "POKY_URL=${POKY_URL}"
    echo "POKY_REQUESTED_REF=${POKY_REF}"
    echo "POKY_COMMIT=$(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo "META_RASPBERRYPI_URL=${META_RASPBERRYPI_URL}"
    echo "META_RASPBERRYPI_REQUESTED_REF=${META_RASPBERRYPI_REF}"
    echo "META_RASPBERRYPI_COMMIT=$(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} > "${OUTPUT_DIR}/source-revisions.txt"

echo
echo "============================================================"
echo "Raspberry Pi 5 Yocto workspace is ready"
echo "============================================================"
echo
echo "Workspace:          ${YOCTO_WORKSPACE}"
echo "Poky:               ${POKY_DIR}"
echo "meta-raspberrypi:   ${META_RASPBERRYPI_DIR}"
echo "Build directory:    ${BUILD_DIR}"
echo "Downloads cache:    ${DOWNLOADS_DIR}"
echo "Shared-state cache: ${SSTATE_DIR}"
echo
echo "Next step:"
echo
echo "    cd ${SCRIPT_DIR}"
echo "    ./build-image.sh"
