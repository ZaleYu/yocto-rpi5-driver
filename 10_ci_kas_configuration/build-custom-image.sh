#!/usr/bin/env bash

# Build the complete Raspberry Pi 5 product image with the full-image kas
# profile, then run the existing artifact checks and evidence collection.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment

BUILD_START="$(date --iso-8601=seconds)"
kas build "${KAS_FULL_IMAGE_PROFILE}"
BUILD_END="$(date --iso-8601=seconds)"

mkdir -p "${SCRIPT_DIR}/validation/output"
cat > "${SCRIPT_DIR}/validation/output/last-kas-image-build.txt" <<BUILD_EOF
PROJECT_ID=${PROJECT_ID}
KAS_VERSION=${KAS_VERSION}
KAS_PROFILE=${KAS_FULL_IMAGE_PROFILE}
KAS_LOCK_FILE=${KAS_LOCK_FILE}
IMAGE_RECIPE=${IMAGE_RECIPE}
MACHINE=${MACHINE}
BUILD_START=${BUILD_START}
BUILD_END=${BUILD_END}
KAS_BUILD_DIR=${KAS_BUILD_DIR}
DEPLOY_DIR=${DEPLOY_DIR}
BUILD_EOF

"${SCRIPT_DIR}/validation/validate-artifacts.sh"
"${SCRIPT_DIR}/validation/collect-build-evidence.sh"

echo
echo "Stage 10 kas-CI image build completed."
echo "Deploy directory: ${DEPLOY_DIR}"
