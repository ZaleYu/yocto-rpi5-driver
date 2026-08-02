#!/usr/bin/env bash

# Build the reusable boot-validation framework through kas.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_run_target "${BOOT_VALIDATION_RECIPE}"
