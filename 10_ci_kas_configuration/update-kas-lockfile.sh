#!/usr/bin/env bash

# Refresh kas/kas.lock.yml from the branches and tag declared in kas/kas.yml.
# Review and test every lockfile change before committing it.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/kas/lib/kas-common.sh"
kas_prepare_environment

BACKUP="${KAS_LOCK_FILE}.before-update"
cp "${KAS_LOCK_FILE}" "${BACKUP}"

kas lock "${KAS_PROJECT_FILE}"

if cmp -s "${BACKUP}" "${KAS_LOCK_FILE}"; then
    echo "Lockfile is unchanged."
else
    echo "Lockfile changed:"
    diff -u "${BACKUP}" "${KAS_LOCK_FILE}" || true
    echo
    echo "Run metadata and image validation before committing this update."
fi

rm -f "${BACKUP}"
