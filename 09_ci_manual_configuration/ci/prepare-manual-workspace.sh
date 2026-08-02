#!/usr/bin/env bash

# Reproduce the Yocto workspace setup explicitly, without kas.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"

ci_require_command git
ci_require_command python3
ci_initialize_output

mkdir -p \
    "${CI_SOURCES_DIR}" \
    "${CI_DOWNLOADS_DIR}" \
    "${CI_SSTATE_DIR}"

if [[ "${CI_CLEAN_SHARED_STATE:-false}" == "true" ]]; then
    ci_log "Removing project Build Directory: ${CI_BUILD_DIR}"
    rm -rf "${CI_BUILD_DIR}"
fi

clone_or_checkout()
{
    local url="$1"
    local ref="$2"
    local destination="$3"

    if [[ ! -d "${destination}/.git" ]]; then
        ci_log "Cloning ${url}"
        git clone --no-tags "${url}" "${destination}"
    fi

    git -C "${destination}" fetch --depth 1 origin "${ref}"
    git -C "${destination}" checkout --detach FETCH_HEAD
}

clone_or_checkout "${POKY_URL}" "${POKY_REF}" "${CI_POKY_DIR}"
clone_or_checkout "${META_RASPBERRYPI_URL}" "${META_RASPBERRYPI_REF}" "${CI_META_RASPBERRYPI_DIR}"

ci_source_bitbake

add_layer_if_missing()
{
    local layer_path="$1"

    if ! bitbake-layers show-layers 2>/dev/null | grep -Fq "${layer_path}"; then
        bitbake-layers add-layer "${layer_path}"
    fi
}

add_layer_if_missing "${CI_META_RASPBERRYPI_DIR}"
add_layer_if_missing "${CUSTOM_LAYER_DIR}"

LOCAL_CONF="${CI_BUILD_DIR}/conf/local.conf"
BEGIN_MARKER="# BEGIN ZALE MANUAL CI"
END_MARKER="# END ZALE MANUAL CI"

sed -i "/^${BEGIN_MARKER}$/,/^${END_MARKER}$/d" "${LOCAL_CONF}"

{
    echo
    echo "${BEGIN_MARKER}"
    cat "${PROJECT_DIR}/config/local.conf.fragment"
    echo
    printf 'DL_DIR = "%s"\n' "${CI_DOWNLOADS_DIR}"
    printf 'SSTATE_DIR = "%s"\n' "${CI_SSTATE_DIR}"
    printf 'BB_NUMBER_THREADS = "%s"\n' "${CI_BB_NUMBER_THREADS}"
    printf 'PARALLEL_MAKE = "-j %s"\n' "${CI_PARALLEL_MAKE_JOBS}"
    cat "${SCRIPT_DIR}/config/ci-local.conf.fragment"
    echo "${END_MARKER}"
} >> "${LOCAL_CONF}"

ci_write_context

{
    echo "POKY_COMMIT=$(git -C "${CI_POKY_DIR}" rev-parse HEAD)"
    echo "META_RASPBERRYPI_COMMIT=$(git -C "${CI_META_RASPBERRYPI_DIR}" rev-parse HEAD)"
} >> "${CI_CONTEXT_FILE}"

bitbake-layers show-layers | tee "${CI_OUTPUT_DIR}/ci-layers.txt"

ci_log "Manual CI workspace prepared."
ci_log "Build directory: ${CI_BUILD_DIR}"
ci_log "Downloads: ${CI_DOWNLOADS_DIR}"
ci_log "Shared state: ${CI_SSTATE_DIR}"
