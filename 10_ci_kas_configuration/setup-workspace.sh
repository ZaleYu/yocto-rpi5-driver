#!/usr/bin/env bash

# Validate the Stage 10 project and let kas create the source and Build
# Directories from the checked-in project configuration and lockfile.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"

CLEAN_BUILD=0

usage()
{
    cat <<'USAGE'
Usage:
    ./setup-workspace.sh [--clean-build]

Options:
    --clean-build    Remove only the Stage 10 kas Build Directory first.
    -h, --help       Show this help message.
USAGE
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --clean-build)
            CLEAN_BUILD=1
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

"${SCRIPT_DIR}/validation/validate-kas-configuration.sh"
kas_prepare_environment

if [[ "${CLEAN_BUILD}" -eq 1 ]]; then
    rm -rf "${KAS_BUILD_DIR}"
    mkdir -p "${KAS_BUILD_DIR}"
fi

kas checkout "${KAS_FULL_IMAGE_PROFILE}"
kas dump "${KAS_FULL_IMAGE_PROFILE}" \
    > "${SCRIPT_DIR}/validation/output/resolved-kas-configuration.yml"

cat > "${SCRIPT_DIR}/validation/output/kas-workspace.txt" <<WORKSPACE_EOF
PROJECT_ID=${PROJECT_ID}
KAS_VERSION=${KAS_VERSION}
KAS_PROJECT_FILE=${KAS_PROJECT_FILE}
KAS_LOCK_FILE=${KAS_LOCK_FILE}
KAS_WORK_DIR=${KAS_WORK_DIR}
KAS_BUILD_DIR=${KAS_BUILD_DIR}
DOWNLOADS_DIR=${DOWNLOADS_DIR}
SSTATE_DIR=${SSTATE_DIR}
IMAGE_RECIPE=${IMAGE_RECIPE}
WORKSPACE_EOF

echo
echo "============================================================"
echo "Stage 10 kas workspace is ready"
echo "============================================================"
echo
echo "kas work directory: ${KAS_WORK_DIR}"
echo "BitBake directory:  ${KAS_BUILD_DIR}"
echo "Project config:     ${KAS_PROJECT_FILE}"
echo "Lockfile:           ${KAS_LOCK_FILE}"
echo
echo "Next steps:"
echo "    ./dump-kas-configuration.sh"
echo "    ./build-custom-image.sh"
