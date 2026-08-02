#!/usr/bin/env bash

# Flatten the included kas files and active lockfile into one resolved YAML
# document for review and CI evidence.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment
OUTPUT="${SCRIPT_DIR}/validation/output/resolved-kas-configuration.yml"
mkdir -p "$(dirname "${OUTPUT}")"
kas dump "${KAS_FULL_IMAGE_PROFILE}" | tee "${OUTPUT}"
