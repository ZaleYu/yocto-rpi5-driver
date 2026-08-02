#!/usr/bin/env bash

# Open an interactive shell with the exact repositories and BitBake environment
# described by the Stage 10 kas configuration.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment
kas shell "${KAS_FULL_IMAGE_PROFILE}"
