#!/usr/bin/env bash

# Execute the manually selected self-hosted CI build profile.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/ci-common.sh"
ci_source_bitbake

case "${CI_BUILD_PROFILE}" in
    components)
        "${PROJECT_DIR}/build-button-driver.sh"
        "${PROJECT_DIR}/build-device-tree-overlay.sh"
        "${PROJECT_DIR}/build-test-tools.sh"
        "${PROJECT_DIR}/build-boot-validation.sh"
        "${PROJECT_DIR}/build-packagegroup.sh"
        ;;

    full-image)
        "${PROJECT_DIR}/build-custom-image.sh"
        ;;

    *)
        ci_die "Unsupported self-hosted build profile: ${CI_BUILD_PROFILE}"
        ;;
esac
