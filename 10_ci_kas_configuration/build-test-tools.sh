#!/usr/bin/env bash

# Build the interactive button test, non-interactive validator, and systemd
# validation unit through kas.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_run_target "${TEST_RECIPE}"
