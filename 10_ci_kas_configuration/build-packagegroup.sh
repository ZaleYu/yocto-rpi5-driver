#!/usr/bin/env bash

# Build the product packagegroup and all selected runtime dependencies through
# the locked kas project configuration.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_run_target "${PACKAGEGROUP_RECIPE}"
