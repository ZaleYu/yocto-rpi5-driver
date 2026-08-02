#!/usr/bin/env bash

# Execute the BitBake Git fetch, unpack, and patch stages, then inspect the
# resolved source directory and commit.

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/validation/output"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ]]; then
    echo "ERROR: Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

"${SCRIPT_DIR}/validation/validate-git-source-metadata.sh"

echo
echo "Running do_fetch..."
bitbake -c fetch "${MODULE_RECIPE}"

echo
echo "Running do_unpack..."
bitbake -c unpack "${MODULE_RECIPE}"

echo
echo "Running do_patch..."
bitbake -c patch "${MODULE_RECIPE}"

RECIPE_ENV="$(mktemp)"
trap 'rm -f "${RECIPE_ENV}"' EXIT
bitbake -e "${MODULE_RECIPE}" > "${RECIPE_ENV}"

RESOLVED_S="$(sed -n 's/^S="\([^"]*\)"/\1/p' "${RECIPE_ENV}" | tail -n 1)"
RESOLVED_WORKDIR="$(sed -n 's/^WORKDIR="\([^"]*\)"/\1/p' "${RECIPE_ENV}" | tail -n 1)"
RESOLVED_SRCREV="$(sed -n 's/^SRCREV="\([^"]*\)"/\1/p' "${RECIPE_ENV}" | tail -n 1)"

FAIL_COUNT=0

check_file()
{
    local path="$1"

    if [[ -f "${path}" ]]; then
        echo "[PASS] ${path}"
    else
        echo "[FAIL] Missing ${path}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

echo
echo "Resolved source inspection"
echo "--------------------------"
echo "WORKDIR: ${RESOLVED_WORKDIR}"
echo "S:       ${RESOLVED_S}"
echo "SRCREV:  ${RESOLVED_SRCREV}"

check_file "${RESOLVED_S}/simple_misc_rw_drv.c"
check_file "${RESOLVED_S}/Makefile"
check_file "${RESOLVED_WORKDIR}/git/LICENSE"

if [[ "${RESOLVED_SRCREV}" == "${DRIVER_GIT_SRCREV}" ]]; then
    echo "[PASS] Resolved SRCREV matches the pinned commit."
else
    echo "[FAIL] Resolved SRCREV does not match the pinned commit."
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

if grep -Fq 'KERNEL_SRC ?=' "${RESOLVED_S}/Makefile" &&
        grep -Eq '^modules_install:' "${RESOLVED_S}/Makefile"; then
    echo "[PASS] Yocto Makefile compatibility patch is applied."
else
    echo "[FAIL] Yocto Makefile compatibility patch is not applied."
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

if git -C "${RESOLVED_WORKDIR}/git" rev-parse HEAD >/dev/null 2>&1; then
    CHECKED_OUT_COMMIT="$(git -C "${RESOLVED_WORKDIR}/git" rev-parse HEAD)"

    if [[ "${CHECKED_OUT_COMMIT}" == "${DRIVER_GIT_SRCREV}" ]]; then
        echo "[PASS] Checked-out Git commit matches SRCREV."
    else
        echo "[FAIL] Checked-out commit is ${CHECKED_OUT_COMMIT}."
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
else
    echo "[WARN] Unpacked source does not expose Git metadata for direct inspection."
    CHECKED_OUT_COMMIT="not-available"
fi

{
    echo "DRIVER_GIT_URL=${DRIVER_GIT_URL}"
    echo "DRIVER_GIT_BRANCH=${DRIVER_GIT_BRANCH}"
    echo "EXPECTED_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "RESOLVED_SRCREV=${RESOLVED_SRCREV}"
    echo "CHECKED_OUT_COMMIT=${CHECKED_OUT_COMMIT}"
    echo "WORKDIR=${RESOLVED_WORKDIR}"
    echo "S=${RESOLVED_S}"
    echo "PATCH_APPLIED=$(grep -Fq 'KERNEL_SRC ?=' "${RESOLVED_S}/Makefile" && echo yes || echo no)"
} > "${OUTPUT_DIR}/fetched-driver-source.txt"

if (( FAIL_COUNT > 0 )); then
    echo
echo "Result: FAIL"
    exit 1
fi

echo
echo "Result: PASS"
