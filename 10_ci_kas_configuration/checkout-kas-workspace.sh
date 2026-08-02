#!/usr/bin/env bash

# Run only the kas checkout phase so repositories and BitBake configuration can
# be inspected before compilation.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment
kas checkout "${KAS_FULL_IMAGE_PROFILE}"

echo "Checkout completed."
echo "Build configuration: ${KAS_BUILD_DIR}/conf"
