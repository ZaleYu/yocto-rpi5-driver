#!/usr/bin/env bash

# Build and deploy only the Raspberry Pi button Device Tree overlay through kas.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_run_target "${OVERLAY_RECIPE}"

[[ -f "${DEPLOY_DIR}/${OVERLAY_FILE}" ]] || {
    echo "ERROR: Overlay was not deployed: ${DEPLOY_DIR}/${OVERLAY_FILE}" >&2
    exit 1
}
