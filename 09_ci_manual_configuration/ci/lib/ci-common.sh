#!/usr/bin/env bash

# Shared path and environment helpers for the Stage 9 manual CI scripts.

set -euo pipefail

CI_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CI_DIR="$(cd "${CI_LIB_DIR}/.." && pwd)"
PROJECT_DIR="$(cd "${CI_DIR}/.." && pwd)"

# shellcheck source=../../environment.conf
source "${PROJECT_DIR}/environment.conf"
# shellcheck source=../config/ci.conf
source "${CI_DIR}/config/ci.conf"

YOCTO_CI_WORK_ROOT="${YOCTO_CI_WORK_ROOT:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/yocto-ci-work}"
YOCTO_CI_CACHE_ROOT="${YOCTO_CI_CACHE_ROOT:-${HOME}/yocto-ci-cache}"

CI_SOURCES_DIR="${YOCTO_CI_WORK_ROOT}/sources"
CI_BUILD_DIR="${YOCTO_CI_WORK_ROOT}/builds/${PROJECT_ID}"
CI_POKY_DIR="${CI_SOURCES_DIR}/poky"
CI_META_RASPBERRYPI_DIR="${CI_SOURCES_DIR}/meta-raspberrypi"
CI_DOWNLOADS_DIR="${YOCTO_CI_CACHE_ROOT}/downloads"
CI_SSTATE_DIR="${YOCTO_CI_CACHE_ROOT}/sstate-cache"
CI_LOG_DIR="${CI_OUTPUT_DIR}/logs"
CI_CONTEXT_FILE="${CI_OUTPUT_DIR}/ci-build-context.env"

export YOCTO_WORKSPACE="${YOCTO_CI_WORK_ROOT}"
export SOURCES_DIR="${CI_SOURCES_DIR}"
export BUILDS_DIR="${YOCTO_CI_WORK_ROOT}"
export DOWNLOADS_DIR="${CI_DOWNLOADS_DIR}"
export SSTATE_DIR="${CI_SSTATE_DIR}"
export POKY_DIR="${CI_POKY_DIR}"
export META_RASPBERRYPI_DIR="${CI_META_RASPBERRYPI_DIR}"
export BUILD_DIR="${CI_BUILD_DIR}"
export DEPLOY_DIR="${CI_BUILD_DIR}/tmp/deploy/images/${MACHINE}"

ci_log()
{
    printf '[CI] %s\n' "$*"
}

ci_die()
{
    printf '[CI][ERROR] %s\n' "$*" >&2
    exit 1
}

ci_require_command()
{
    command -v "$1" >/dev/null 2>&1 || ci_die "Required command is missing: $1"
}

ci_initialize_output()
{
    mkdir -p "${CI_OUTPUT_DIR}" "${CI_LOG_DIR}"
}

ci_source_bitbake()
{
    [[ -f "${CI_POKY_DIR}/oe-init-build-env" ]] ||
        ci_die "Poky workspace is not prepared: ${CI_POKY_DIR}"

    # shellcheck disable=SC1091
    source "${CI_POKY_DIR}/oe-init-build-env" "${CI_BUILD_DIR}" >/dev/null
}

ci_write_context()
{
    ci_initialize_output

    cat > "${CI_CONTEXT_FILE}" <<CONTEXT_EOF
PROJECT_ID=${PROJECT_ID}
CI_BUILD_PROFILE=${CI_BUILD_PROFILE}
YOCTO_CI_WORK_ROOT=${YOCTO_CI_WORK_ROOT}
YOCTO_CI_CACHE_ROOT=${YOCTO_CI_CACHE_ROOT}
CI_POKY_DIR=${CI_POKY_DIR}
CI_META_RASPBERRYPI_DIR=${CI_META_RASPBERRYPI_DIR}
CI_BUILD_DIR=${CI_BUILD_DIR}
CI_DOWNLOADS_DIR=${CI_DOWNLOADS_DIR}
CI_SSTATE_DIR=${CI_SSTATE_DIR}
MACHINE=${MACHINE}
IMAGE_RECIPE=${IMAGE_RECIPE}
GITHUB_RUN_ID=${GITHUB_RUN_ID:-local}
GITHUB_RUN_NUMBER=${GITHUB_RUN_NUMBER:-local}
GITHUB_SHA=${GITHUB_SHA:-$(git -C "${PROJECT_DIR}" rev-parse HEAD 2>/dev/null || echo unknown)}
CONTEXT_EOF
}
