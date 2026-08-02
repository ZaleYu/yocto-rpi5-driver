#!/usr/bin/env bash

# Validate the modular kas project, lockfile, CI helpers, and GitHub workflow.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

mkdir -p "${OUTPUT_DIR}"
exec > >(tee "${OUTPUT_DIR}/kas-configuration-validation.txt") 2>&1

PASS_COUNT=0
FAIL_COUNT=0

pass()
{
    PASS_COUNT=$((PASS_COUNT + 1))
    echo "[PASS] $1"
}

fail()
{
    FAIL_COUNT=$((FAIL_COUNT + 1))
    echo "[FAIL] $1"
}

REQUIRED_FILES=(
    "${KAS_PROJECT_FILE}"
    "${KAS_LOCK_FILE}"
    "${KAS_DIR}/conf/rpi5.yml"
    "${KAS_DIR}/conf/product.yml"
    "${KAS_DIR}/conf/ci.yml"
    "${KAS_METADATA_PROFILE}"
    "${KAS_COMPONENTS_PROFILE}"
    "${KAS_FULL_IMAGE_PROFILE}"
    "${PROJECT_DIR}/github-actions/10-yocto-kas-ci.yml"
    "${PROJECT_DIR}/ci/validate_kas.py"
    "${PROJECT_DIR}/ci/validate_workflow.py"
    "${PROJECT_DIR}/ci/prepare-kas-workspace.sh"
    "${PROJECT_DIR}/ci/run-metadata-validation.sh"
    "${PROJECT_DIR}/ci/run-selected-build.sh"
    "${PROJECT_DIR}/ci/collect-ci-evidence.sh"
    "${PROJECT_DIR}/ci/collect-failure-context.sh"
)

for required_file in "${REQUIRED_FILES[@]}"; do
    if [[ -f "${required_file}" ]]; then
        pass "Required file exists: ${required_file#${PROJECT_DIR}/}"
    else
        fail "Required file is missing: ${required_file#${PROJECT_DIR}/}"
    fi
done

if python3 "${PROJECT_DIR}/ci/validate_kas.py"; then
    pass "Offline kas semantic validation passes."
else
    fail "Offline kas semantic validation failed."
fi

if python3 "${PROJECT_DIR}/ci/validate_workflow.py"; then
    pass "GitHub Actions semantic validation passes."
else
    fail "GitHub Actions semantic validation failed."
fi

WORKFLOW="${PROJECT_DIR}/github-actions/10-yocto-kas-ci.yml"

if grep -Fq 'PROJECT_PATH: 10_ci_kas_configuration' "${WORKFLOW}"; then
    pass "Workflow targets the Stage 10 project directory."
else
    fail "Workflow PROJECT_PATH is incorrect."
fi

if grep -Fq 'runs-on: ubuntu-24.04' "${WORKFLOW}"; then
    pass "Metadata job pins Ubuntu 24.04."
else
    fail "Metadata job does not pin Ubuntu 24.04."
fi

if grep -Fq 'runs-on: [self-hosted, linux, x64, yocto]' "${WORKFLOW}"; then
    pass "Compilation profiles require the labeled self-hosted runner."
else
    fail "Self-hosted runner labels are missing."
fi

if grep -Fq 'prepare-kas-workspace.sh' "${WORKFLOW}" &&
        ! grep -Fq 'prepare-manual-workspace.sh' "${WORKFLOW}"; then
    pass "Workflow uses kas workspace setup rather than the Stage 9 manual helper."
else
    fail "Workflow has not fully migrated to kas."
fi

if ! grep -Fq 'bitbake-layers add-layer' "${WORKFLOW}" &&
        ! grep -Fq 'git clone' "${WORKFLOW}"; then
    pass "Workflow delegates source and layer setup to kas."
else
    fail "Workflow still contains manual source or layer setup."
fi

if grep -Fq 'permissions:' "${WORKFLOW}" &&
        grep -Fq 'contents: read' "${WORKFLOW}" &&
        grep -Fq 'persist-credentials: false' "${WORKFLOW}"; then
    pass "Workflow follows the read-only checkout policy."
else
    fail "Workflow permission policy is incomplete."
fi

if grep -Fq 'upload_wic_image:' "${WORKFLOW}" &&
        grep -Fq 'compression-level: 0' "${WORKFLOW}"; then
    pass "Large WIC upload remains explicit and avoids recompression."
else
    fail "WIC artifact policy is incomplete."
fi

if ! grep -Fq 'actions/cache' "${WORKFLOW}"; then
    pass "Workflow keeps large Yocto caches on the self-hosted runner."
else
    fail "Workflow must not upload the large Yocto caches through actions/cache."
fi

if grep -Eq '^KAS_VERSION="5\.4"' "${PROJECT_DIR}/environment.conf"; then
    pass "Project pins kas 5.4."
else
    fail "Project kas version is not pinned to 5.4."
fi

echo
echo "Summary"
echo "-------"
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
