#!/usr/bin/env bash

# Shared helpers for local kas checkout, shell, and build wrappers.

set -euo pipefail

KAS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${KAS_LIB_DIR}/../.." && pwd)"

# shellcheck source=../../environment.conf
source "${PROJECT_DIR}/environment.conf"

kas_die()
{
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

kas_require_command()
{
    command -v "$1" >/dev/null 2>&1 ||
        kas_die "Required command is missing: $1"
}

kas_prepare_environment()
{
    kas_require_command kas
    kas_require_command git

    mkdir -p \
        "${KAS_WORK_DIR}" \
        "${KAS_BUILD_DIR}" \
        "${DOWNLOADS_DIR}" \
        "${SSTATE_DIR}" \
        "${PROJECT_DIR}/validation/output"

    export KAS_WORK_DIR
    export KAS_BUILD_DIR
    export YOCTO_DOWNLOADS_DIR="${DOWNLOADS_DIR}"
    export YOCTO_SSTATE_DIR="${SSTATE_DIR}"
    export LANG="${LANG:-en_US.UTF-8}"
    export LC_ALL="${LC_ALL:-en_US.UTF-8}"
}

kas_profile_path()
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
            kas_die "Unknown kas profile: $1"
            ;;
    esac
}

kas_run_target()
{
    local target="$1"

    kas_prepare_environment
    KAS_TARGET="${target}" kas build "${KAS_FULL_IMAGE_PROFILE}"
}
