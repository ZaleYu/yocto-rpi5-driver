#!/usr/bin/env bash

#
# Fetch, unpack, and patch the Git-sourced button Driver and unpack the
# Device Tree overlay source.
#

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

"${SCRIPT_DIR}/validation/validate-boot-validation-metadata.sh"

bitbake -c fetch "${DRIVER_RECIPE}"
bitbake -c unpack "${DRIVER_RECIPE}"
bitbake -c patch "${DRIVER_RECIPE}"

bitbake -c fetch "${OVERLAY_RECIPE}"
bitbake -c unpack "${OVERLAY_RECIPE}"

DRIVER_ENV="$(mktemp)"
OVERLAY_ENV="$(mktemp)"

cleanup()
{
    rm -f "${DRIVER_ENV}" "${OVERLAY_ENV}"
}

trap cleanup EXIT

bitbake -e "${DRIVER_RECIPE}" > "${DRIVER_ENV}"
bitbake -e "${OVERLAY_RECIPE}" > "${OVERLAY_ENV}"

DRIVER_S="$(
    sed -n 's/^S="\([^"]*\)"/\1/p' "${DRIVER_ENV}" |
        tail -n 1
)"

DRIVER_WORKDIR="$(
    sed -n 's/^WORKDIR="\([^"]*\)"/\1/p' "${DRIVER_ENV}" |
        tail -n 1
)"

OVERLAY_S="$(
    sed -n 's/^S="\([^"]*\)"/\1/p' "${OVERLAY_ENV}" |
        tail -n 1
)"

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

check_file "${DRIVER_S}/rpi_button_input.c"
check_file "${DRIVER_S}/Makefile"
check_file "${OVERLAY_S}/rpi-button-overlay.dts"

if grep -Fq 'KERNEL_SRC ?=' "${DRIVER_S}/Makefile" &&
        grep -Eq '^modules_install:' "${DRIVER_S}/Makefile"; then
    echo "[PASS] Yocto Makefile patch is applied."
else
    echo "[FAIL] Yocto Makefile patch is not applied."
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

if grep -Fq '.remove_new = rpi_button_remove' \
        "${DRIVER_S}/rpi_button_input.c"; then
    echo "[PASS] Linux 6.6 platform remove callback patch is applied."
else
    echo "[FAIL] Linux 6.6 platform remove callback patch is not applied."
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

CHECKED_OUT_COMMIT="$(
    git -C "${DRIVER_WORKDIR}/git" rev-parse HEAD 2>/dev/null ||
        echo not-available
)"

if [[ "${CHECKED_OUT_COMMIT}" == "${DRIVER_GIT_SRCREV}" ]]; then
    echo "[PASS] Checked-out Driver commit matches SRCREV."
else
    echo "[WARN] Direct Git commit inspection returned ${CHECKED_OUT_COMMIT}."
fi

{
    echo "DRIVER_GIT_URL=${DRIVER_GIT_URL}"
    echo "EXPECTED_SRCREV=${DRIVER_GIT_SRCREV}"
    echo "CHECKED_OUT_COMMIT=${CHECKED_OUT_COMMIT}"
    echo "DRIVER_S=${DRIVER_S}"
    echo "OVERLAY_S=${OVERLAY_S}"
    echo "MAKEFILE_PATCH_APPLIED=$(
        grep -Fq 'KERNEL_SRC ?=' "${DRIVER_S}/Makefile" &&
            echo yes ||
            echo no
    )"
    echo "REMOVE_NEW_PATCH_APPLIED=$(
        grep -Fq '.remove_new = rpi_button_remove' \
            "${DRIVER_S}/rpi_button_input.c" &&
            echo yes ||
            echo no
    )"
} > "${OUTPUT_DIR}/fetched-button-source.txt"

if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL"
    exit 1
fi

echo "Result: PASS"
