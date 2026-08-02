#!/usr/bin/env bash

#
# Prepare Poky, meta-raspberrypi, the custom layer, and an independent Build
# Directory for the Stage 9 manual GitHub Actions CI project.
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
    --update-sources    Update Poky and meta-raspberrypi to configured refs.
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
        echo "ERROR: Yocto paths must not contain spaces: ${checked_path}" >&2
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

REQUIRED_FILES=(
    "${CUSTOM_LAYER_DIR}/conf/layer.conf"
    "${CUSTOM_LAYER_DIR}/recipes-core/images/zale-rpi5-image.bb"
    "${CUSTOM_LAYER_DIR}/recipes-core/packagegroups/packagegroup-zale-rpi5.bb"
    "${CUSTOM_LAYER_DIR}/recipes-core/zale-image-release/zale-image-release_1.0.bb"
    "${CUSTOM_LAYER_DIR}/recipes-kernel/rpi-button-input/rpi-button-input_git.bb"
    "${CUSTOM_LAYER_DIR}/recipes-kernel/rpi-button-input/files/0001-Makefile-support-Yocto-module-class.patch"
    "${CUSTOM_LAYER_DIR}/recipes-kernel/rpi-button-input/files/0002-platform-driver-use-remove-new-for-linux-6.6.patch"
    "${CUSTOM_LAYER_DIR}/recipes-bsp/rpi-button-overlay/rpi-button-overlay_git.bb"
    "${CUSTOM_LAYER_DIR}/recipes-test/rpi-button-test/rpi-button-test_1.0.bb"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/zale-boot-validation_1.0.bb"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-validation-lib.sh"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-boot-validation"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-boot-validation-summary"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/boot-validation.conf"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-boot-validation.service"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-boot-validation-failure.service"
    "${CUSTOM_LAYER_DIR}/recipes-validation/zale-boot-validation/files/zale-validation-tmpfiles.conf"
    "${PROJECT_DIR}/github-actions/09-yocto-manual-ci.yml"
    "${PROJECT_DIR}/ci/config/ci.conf"
    "${PROJECT_DIR}/ci/config/ci-local.conf.fragment"
    "${PROJECT_DIR}/ci/config/ubuntu-24.04-packages.txt"
    "${PROJECT_DIR}/ci/lib/ci-common.sh"
    "${PROJECT_DIR}/ci/install-host-dependencies.sh"
    "${PROJECT_DIR}/ci/run-static-validation.sh"
    "${PROJECT_DIR}/ci/prepare-manual-workspace.sh"
    "${PROJECT_DIR}/ci/run-metadata-validation.sh"
    "${PROJECT_DIR}/ci/run-selected-build.sh"
    "${PROJECT_DIR}/ci/collect-ci-evidence.sh"
    "${PROJECT_DIR}/ci/collect-failure-context.sh"
    "${PROJECT_DIR}/ci/run-local-ci.sh"
    "${PROJECT_DIR}/ci/validate_workflow.py"
    "${PROJECT_DIR}/validation/validate-ci-configuration.sh"
    "${LOCAL_CONF_FRAGMENT}"
)

for required_file in "${REQUIRED_FILES[@]}"; do
    if [[ ! -f "${required_file}" ]]; then
        echo "ERROR: Required project file is missing: ${required_file}" >&2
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
            echo "Commit, stash, or discard them before continuing." >&2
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

prepare_repository "Poky" "${POKY_URL}" "${POKY_REF}" "${POKY_DIR}"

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
BEGIN_MARKER="# BEGIN ZALE BOOT VALIDATION"
END_MARKER="# END ZALE BOOT VALIDATION"

if [[ ! -f "${LOCAL_CONF}" ]]; then
    echo "ERROR: local.conf was not created in ${BUILD_DIR}/conf" >&2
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

RECIPES=(
    "${DRIVER_RECIPE}"
    "${OVERLAY_RECIPE}"
    "${TEST_RECIPE}"
    "${IMAGE_RELEASE_RECIPE}"
    "${BOOT_VALIDATION_RECIPE}"
    "${PACKAGEGROUP_RECIPE}"
    "${IMAGE_RECIPE}"
)

for recipe in "${RECIPES[@]}"; do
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
    echo "DRIVER_GIT_URL=${DRIVER_GIT_URL}"
    echo "DRIVER_GIT_BRANCH=${DRIVER_GIT_BRANCH}"
    echo "DRIVER_GIT_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "CUSTOM_LAYER_DIR=${CUSTOM_LAYER_DIR}"
    echo "BOOT_VALIDATION_RECIPE=${BOOT_VALIDATION_RECIPE}"
    echo "PACKAGEGROUP_RECIPE=${PACKAGEGROUP_RECIPE}"
    echo "IMAGE_RECIPE=${IMAGE_RECIPE}"
} > "${OUTPUT_DIR}/source-revisions.txt"

echo
echo "============================================================"
echo "Stage 9 manual CI workspace is ready"
echo "============================================================"
echo
echo "Build directory:  ${BUILD_DIR}"
echo "Custom image:     ${IMAGE_RECIPE}"
echo "Packagegroup:     ${PACKAGEGROUP_RECIPE}"
echo "Validation recipe:${BOOT_VALIDATION_RECIPE}"
echo "Driver SRCREV:    ${DRIVER_GIT_SRCREV}"
echo
echo "Next steps:"
echo "    ./validation/validate-ci-configuration.sh"
echo "    ./validation/validate-boot-validation-metadata.sh"
echo "    ./fetch-button-source.sh"
echo "    ./build-button-driver.sh"
echo "    ./build-device-tree-overlay.sh"
echo "    ./build-test-tools.sh"
echo "    ./build-boot-validation.sh"
echo "    ./build-packagegroup.sh"
echo "    ./build-custom-image.sh"
echo "    ./install-github-workflow.sh"
