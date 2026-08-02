#!/usr/bin/env bash

# Parse the complete BitBake metadata inside the kas-managed environment.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
ci_initialize_output
ci_require_command kas

kas shell "${KAS_METADATA_PROFILE}" -c \
    "bitbake -p && bitbake -e ${IMAGE_RECIPE} > '${CI_OUTPUT_DIR}/bitbake-image-environment.txt' && bitbake-layers show-layers > '${CI_OUTPUT_DIR}/bitbake-layers.txt' && bitbake-layers show-recipes ${IMAGE_RECIPE} > '${CI_OUTPUT_DIR}/image-recipe-discovery.txt'"

{
    grep -E \
        '^(MACHINE|DISTRO|INIT_MANAGER|IMAGE_INSTALL|IMAGE_BOOT_FILES|RPI_EXTRA_CONFIG)=' \
        "${CI_OUTPUT_DIR}/bitbake-image-environment.txt" || true
} > "${CI_OUTPUT_DIR}/resolved-image-variables.txt"

ci_log "BitBake metadata validation completed."
