#!/usr/bin/env bash

# Build only the Raspberry Pi button out-of-tree kernel module through kas.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_run_target "${DRIVER_RECIPE}"
