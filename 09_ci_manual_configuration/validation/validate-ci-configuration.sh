#!/usr/bin/env bash

# Validate the manual GitHub Actions workflow and CI helper configuration.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=../environment.conf
source "${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

mkdir -p "${OUTPUT_DIR}"
exec > >(tee "${OUTPUT_DIR}/ci-configuration-validation.txt") 2>&1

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

WORKFLOW="${PROJECT_DIR}/github-actions/09-yocto-manual-ci.yml"
INSTALL_SCRIPT="${PROJECT_DIR}/install-github-workflow.sh"
CI_DIR="${PROJECT_DIR}/ci"

REQUIRED_FILES=(
    "${WORKFLOW}"
    "${INSTALL_SCRIPT}"
    "${PROJECT_DIR}/remove-github-workflow.sh"
    "${CI_DIR}/config/ci.conf"
    "${CI_DIR}/config/ci-local.conf.fragment"
    "${CI_DIR}/config/ubuntu-24.04-packages.txt"
    "${CI_DIR}/lib/ci-common.sh"
    "${CI_DIR}/install-host-dependencies.sh"
    "${CI_DIR}/run-static-validation.sh"
    "${CI_DIR}/prepare-manual-workspace.sh"
    "${CI_DIR}/run-metadata-validation.sh"
    "${CI_DIR}/run-selected-build.sh"
    "${CI_DIR}/collect-ci-evidence.sh"
    "${CI_DIR}/collect-failure-context.sh"
    "${CI_DIR}/run-local-ci.sh"
    "${CI_DIR}/validate_workflow.py"
)

for required_file in "${REQUIRED_FILES[@]}"; do
    if [[ -f "${required_file}" ]]; then
        pass "Required CI file exists: ${required_file#${PROJECT_DIR}/}"
    else
        fail "Required CI file is missing: ${required_file#${PROJECT_DIR}/}"
    fi
done

if python3 "${CI_DIR}/validate_workflow.py"; then
    pass "Workflow semantic validation passes."
else
    fail "Workflow semantic validation failed."
fi

if grep -Fq 'PROJECT_PATH: 09_ci_manual_configuration' "${WORKFLOW}"; then
    pass "Workflow targets the Stage 9 project directory."
else
    fail "Workflow PROJECT_PATH is incorrect."
fi

if grep -Fq 'runs-on: ubuntu-24.04' "${WORKFLOW}"; then
    pass "Metadata job pins a Scarthgap-supported Ubuntu runner."
else
    fail "Metadata job does not pin Ubuntu 24.04."
fi

if grep -Fq 'runs-on: [self-hosted, linux, x64, yocto]' "${WORKFLOW}"; then
    pass "Compilation profiles require a labeled self-hosted runner."
else
    fail "Self-hosted runner labels are missing or incorrect."
fi

if grep -Fq 'permissions:' "${WORKFLOW}" &&
        grep -Fq 'contents: read' "${WORKFLOW}"; then
    pass "Workflow uses read-only repository permission."
else
    fail "Workflow permission policy is incomplete."
fi

if grep -Fq 'persist-credentials: false' "${WORKFLOW}"; then
    pass "Checkout credentials are not persisted."
else
    fail "Checkout credentials should not be persisted."
fi

if grep -Fq 'build_profile:' "${WORKFLOW}" &&
        grep -Fq 'components' "${WORKFLOW}" &&
        grep -Fq 'full-image' "${WORKFLOW}"; then
    pass "Manual build profiles are declared."
else
    fail "Manual build profiles are incomplete."
fi

if grep -Fq 'upload_wic_image:' "${WORKFLOW}" &&
        grep -Fq 'compression-level: 0' "${WORKFLOW}"; then
    pass "WIC upload is explicit and avoids recompressing bzip2 output."
else
    fail "WIC artifact policy is incomplete."
fi

if grep -Fq 'retention-days: 14' "${WORKFLOW}" &&
        grep -Fq 'retention-days: 3' "${WORKFLOW}"; then
    pass "Evidence and image artifacts use separate retention periods."
else
    fail "Artifact retention policy is incomplete."
fi

if ! grep -Fq 'actions/cache' "${WORKFLOW}"; then
    pass "Workflow does not upload large Yocto caches to GitHub cache storage."
else
    fail "This stage intentionally avoids actions/cache for Yocto DL_DIR and sstate."
fi

if grep -Fq '.github/workflows' "${INSTALL_SCRIPT}"; then
    pass "Install script targets the repository-level workflow directory."
else
    fail "Workflow install target is incorrect."
fi

if grep -Fq 'BB_DISKMON_DIRS' "${CI_DIR}/config/ci-local.conf.fragment"; then
    pass "CI BitBake configuration monitors free disk space."
else
    fail "CI disk monitoring is not configured."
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
