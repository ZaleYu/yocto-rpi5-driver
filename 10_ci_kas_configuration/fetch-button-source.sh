#!/usr/bin/env bash

# Use the kas-managed BitBake environment to fetch, unpack, and patch the
# Git-sourced button Driver and unpack the Device Tree overlay source.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment

kas shell "${KAS_FULL_IMAGE_PROFILE}" -c \
    "bitbake -c fetch ${DRIVER_RECIPE} && \
     bitbake -c unpack ${DRIVER_RECIPE} && \
     bitbake -c patch ${DRIVER_RECIPE} && \
     bitbake -c fetch ${OVERLAY_RECIPE} && \
     bitbake -c unpack ${OVERLAY_RECIPE}"

echo "Driver fetch, unpack, and patch tasks completed through kas."
