#!/usr/bin/env bash

# Shared path and environment helpers for the Stage 10 kas CI scripts.

set -euo pipefail

CI_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CI_DIR="$(cd "${CI_LIB_DIR}/.." && pwd)"
PROJECT_DIR="$(cd "${CI_DIR}/.." && pwd)"

# shellcheck source=../../environment.conf
source "${PROJECT_DIR}/environment.conf"
# shellcheck source=../config/ci.conf
source "${CI_DIR}/config/ci.conf"

YOCTO_CI_WORK_ROOT="${YOCTO_CI_WORK_ROOT:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/yocto-kas-work}"
YOCTO_CI_CACHE_ROOT="${YOCTO_CI_CACHE_ROOT:-${HOME}/yocto-ci-cache}"

CI_KAS_WORK_DIR="${YOCTO_CI_WORK_ROOT}/kas-work/${PROJECT_ID}"
CI_KAS_BUILD_DIR="${YOCTO_CI_WORK_ROOT}/builds/${PROJECT_ID}"
CI_DOWNLOADS_DIR="${YOCTO_CI_CACHE_ROOT}/downloads"
CI_SSTATE_DIR="${YOCTO_CI_CACHE_ROOT}/sstate-cache"
CI_DEPLOY_DIR="${CI_KAS_BUILD_DIR}/tmp/deploy/images/${MACHINE}"
CI_LOG_DIR="${CI_OUTPUT_DIR}/logs"
CI_CONTEXT_FILE="${CI_OUTPUT_DIR}/ci-build-context.env"

export KAS_WORK_DIR="${CI_KAS_WORK_DIR}"
export KAS_BUILD_DIR="${CI_KAS_BUILD_DIR}"
export YOCTO_DOWNLOADS_DIR="${CI_DOWNLOADS_DIR}"
export YOCTO_SSTATE_DIR="${CI_SSTATE_DIR}"
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"

# Keep the common project scripts aligned with the kas Build Directory.
export BUILD_DIR="${CI_KAS_BUILD_DIR}"
export DEPLOY_DIR="${CI_DEPLOY_DIR}"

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
    mkdir -p \
        "${CI_OUTPUT_DIR}" \
        "${CI_LOG_DIR}" \
        "${CI_KAS_WORK_DIR}" \
        "${CI_KAS_BUILD_DIR}" \
        "${CI_DOWNLOADS_DIR}" \
        "${CI_SSTATE_DIR}"
}

ci_profile_path()
{
    case "$1" in
        metadata)
            printf '%s\n' "${KAS_METADATA_PROFILE}"
            ;;
        components)
            printf '%s\n' "${KAS_COMPONENTS_PROFILE}"
            ;;
        full-image)
            printf '%s\n' "${KAS_FULL_IMAGE_PROFILE}"
            ;;
        *)
            ci_die "Unknown CI build profile: $1"
            ;;
    esac
}

ci_write_context()
{
    ci_initialize_output

    cat > "${CI_CONTEXT_FILE}" <<CONTEXT_EOF
PROJECT_ID=${PROJECT_ID}
CI_BUILD_PROFILE=${CI_BUILD_PROFILE}
KAS_VERSION=${KAS_VERSION}
KAS_PROJECT_FILE=${KAS_PROJECT_FILE}
KAS_LOCK_FILE=${KAS_LOCK_FILE}
KAS_WORK_DIR=${CI_KAS_WORK_DIR}
KAS_BUILD_DIR=${CI_KAS_BUILD_DIR}
YOCTO_DOWNLOADS_DIR=${CI_DOWNLOADS_DIR}
YOCTO_SSTATE_DIR=${CI_SSTATE_DIR}
MACHINE=${MACHINE}
IMAGE_RECIPE=${IMAGE_RECIPE}
GITHUB_RUN_ID=${GITHUB_RUN_ID:-local}
GITHUB_SHA=${GITHUB_SHA:-unknown}
CONTEXT_EOF
}
