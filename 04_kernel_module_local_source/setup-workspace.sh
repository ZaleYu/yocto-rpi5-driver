#!/usr/bin/env bash

#
# Prepare the external sources and independent BitBake Build Directory for the
# local-source out-of-tree kernel-module project.
#
# Usage:
#
#   ./setup-workspace.sh
#   ./setup-workspace.sh --update-sources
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
    --update-sources    Fetch configured refs and update existing sources.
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

for checked_path in "${YOCTO_WORKSPACE}" "${PROJECT_DIR}"; do
    if [[ "${checked_path}" =~ [[:space:]] ]]; then
        echo "ERROR: Yocto project and workspace paths must not contain spaces:" >&2
        echo "       ${checked_path}" >&2
        exit 1
    fi
done

for command_name in git python3; do
    if ! command -v "${command_name}" >/dev/null 2>&1; then
        echo "ERROR: Required command is missing: ${command_name}" >&2
        echo "Run 00_yocto_host_environment first." >&2
        exit 1
    fi
done

MODULE_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/simple-misc-rw_1.0.bb"
MODULE_SOURCE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files/simple_misc_rw_drv.c"
MODULE_MAKEFILE_PATH="${CUSTOM_LAYER_DIR}/recipes-kernel/simple-misc-rw/files/Makefile"
TEST_RECIPE_PATH="${CUSTOM_LAYER_DIR}/recipes-apps/simple-misc-rw-test/simple-misc-rw-test_1.0.bb"
TEST_SOURCE_PATH="${CUSTOM_LAYER_DIR}/recipes-apps/simple-misc-rw-test/files/simple_misc_rw_test.c"

for required_file in \
    "${CUSTOM_LAYER_DIR}/conf/layer.conf" \
    "${MODULE_RECIPE_PATH}" \
    "${MODULE_SOURCE_PATH}" \
    "${MODULE_MAKEFILE_PATH}" \
    "${TEST_RECIPE_PATH}" \
    "${TEST_SOURCE_PATH}" \
    "${LOCAL_CONF_FRAGMENT}"; do
    if [[ ! -f "${required_file}" ]]; then
        echo "ERROR: Required project file is missing:" >&2
        echo "       ${required_file}" >&2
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
    local update_repository

    echo
    echo "Preparing ${name}..."

    if [[ ! -d "${repo_dir}/.git" ]]; then
        git clone "${url}" "${repo_dir}"
        update_repository=1
    else
        update_repository="${UPDATE_SOURCES}"

        if [[ -n "$(git -C "${repo_dir}" status --porcelain)" ]]; then
            echo "ERROR: ${repo_dir} contains uncommitted changes." >&2
            exit 1
        fi
    fi

    if [[ "${update_repository}" -eq 1 ]]; then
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

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

add_layer_if_missing()
{
    local layer_path="$1"

    if ! bitbake-layers show-layers 2>/dev/null |
            grep -Fq "${layer_path}"; then
        echo "Adding layer: ${layer_path}"
        bitbake-layers add-layer "${layer_path}"
    else
        echo "Layer is already configured: ${layer_path}"
    fi
}

add_layer_if_missing "${META_RASPBERRYPI_DIR}"
add_layer_if_missing "${CUSTOM_LAYER_DIR}"

LOCAL_CONF="${BUILD_DIR}/conf/local.conf"
BEGIN_MARKER="# BEGIN ZALE LOCAL KERNEL MODULE"
END_MARKER="# END ZALE LOCAL KERNEL MODULE"

if [[ ! -f "${LOCAL_CONF}" ]]; then
    echo "ERROR: local.conf was not created." >&2
    exit 1
fi

sed -i "/^${BEGIN_MARKER}$/,/^${END_MARKER}$/d" "${LOCAL_CONF}"

{
    echo
    echo "${BEGIN_MARKER}"
    cat "${LOCAL_CONF_FRAGMENT}"
    echo
    printf 'DL_DIR = "%s"\n' "${DOWNLOADS_DIR}"
    printf 'SSTATE_DIR = "%s"\n' "${SSTATE_DIR}"
    echo "${END_MARKER}"
} >> "${LOCAL_CONF}"

echo
echo "Checking recipe discovery..."

for recipe in "${MODULE_RECIPE}" "${TEST_RECIPE}"; do
    if ! bitbake-layers show-recipes "${recipe}" |
            grep -Fq "${recipe}"; then
        echo "ERROR: Recipe is not visible to BitBake: ${recipe}" >&2
        exit 1
    fi
done

{
    echo "PROJECT_ID=${PROJECT_ID}"
    echo "GENERATED_AT=$(date --iso-8601=seconds)"
    echo "POKY_URL=${POKY_URL}"
    echo "POKY_REQUESTED_REF=${POKY_REF}"
    echo "POKY_COMMIT=$(git -C "${POKY_DIR}" rev-parse HEAD)"
    echo "META_RASPBERRYPI_URL=${META_RASPBERRYPI_URL}"
    echo "META_RASPBERRYPI_REQUESTED_REF=${META_RASPBERRYPI_REF}"
    echo "META_RASPBERRYPI_COMMIT=$(git -C "${META_RASPBERRYPI_DIR}" rev-parse HEAD)"
    echo "CUSTOM_LAYER_DIR=${CUSTOM_LAYER_DIR}"
    echo "MODULE_RECIPE=${MODULE_RECIPE}"
    echo "MODULE_PACKAGE=${MODULE_PACKAGE}"
    echo "TEST_RECIPE=${TEST_RECIPE}"
} > "${OUTPUT_DIR}/source-revisions.txt"

echo
echo "============================================================"
echo "Local kernel-module workspace is ready"
echo "============================================================"
echo
echo "Build directory: ${BUILD_DIR}"
echo "Module recipe:   ${MODULE_RECIPE}"
echo "Module package:  ${MODULE_PACKAGE}"
echo "Test recipe:     ${TEST_RECIPE}"
echo
echo "Next steps:"
echo "    ./validation/validate-module-metadata.sh"
echo "    ./build-kernel-module.sh"
echo "    ./build-test-application.sh"
echo "    ./build-image.sh"
