#!/usr/bin/env bash

# Validate the CI configuration and parse the complete image metadata graph.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
ci_initialize_output
ci_source_bitbake

"${PROJECT_DIR}/validation/validate-ci-configuration.sh"
"${PROJECT_DIR}/validation/validate-boot-validation-metadata.sh"

bitbake -p 2>&1 | tee "${CI_OUTPUT_DIR}/bitbake-parse.log"
bitbake -e "${IMAGE_RECIPE}" > "${CI_OUTPUT_DIR}/${IMAGE_RECIPE}.env"

{
    grep -E '^(MACHINE|DISTRO|INIT_MANAGER|IMAGE_INSTALL|IMAGE_BOOT_FILES|RPI_EXTRA_CONFIG)=' \
        "${CI_OUTPUT_DIR}/${IMAGE_RECIPE}.env" || true
} > "${CI_OUTPUT_DIR}/resolved-image-variables.txt"

echo "Result: PASS"
