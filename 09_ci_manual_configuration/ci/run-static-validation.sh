#!/usr/bin/env bash

# Run fast checks that do not require Poky or a BitBake workspace.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "${SCRIPT_DIR}/lib/ci-common.sh"
ci_initialize_output

REPORT="${CI_OUTPUT_DIR}/static-validation.txt"
exec > >(tee "${REPORT}") 2>&1

FAIL_COUNT=0

while IFS= read -r script; do
    if bash -n "${script}"; then
        echo "[PASS] bash -n ${script#${PROJECT_DIR}/}"
    else
        echo "[FAIL] bash -n ${script#${PROJECT_DIR}/}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done < <(find "${PROJECT_DIR}" -type f -name '*.sh' -print | sort)

for script in \
    "${PROJECT_DIR}/meta-zale-rpi5/recipes-validation/zale-boot-validation/files/zale-validation-lib.sh" \
    "${PROJECT_DIR}/meta-zale-rpi5/recipes-validation/zale-boot-validation/files/zale-boot-validation" \
    "${PROJECT_DIR}/meta-zale-rpi5/recipes-validation/zale-boot-validation/files/zale-boot-validation-summary"; do

    if sh -n "${script}"; then
        echo "[PASS] sh -n ${script#${PROJECT_DIR}/}"
    else
        echo "[FAIL] sh -n ${script#${PROJECT_DIR}/}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

BUILD_TMP="$(mktemp -d)"
trap 'rm -rf "${BUILD_TMP}"' EXIT

for source_file in \
    "${PROJECT_DIR}/meta-zale-rpi5/recipes-test/rpi-button-test/files/rpi_button_test.c" \
    "${PROJECT_DIR}/meta-zale-rpi5/recipes-test/rpi-button-test/files/rpi_button_validate.c"; do

    output="${BUILD_TMP}/$(basename "${source_file}" .c)"

    if gcc -std=c11 -Wall -Wextra -Werror -pedantic "${source_file}" -o "${output}"; then
        echo "[PASS] strict host compile ${source_file#${PROJECT_DIR}/}"
    else
        echo "[FAIL] strict host compile ${source_file#${PROJECT_DIR}/}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

if python3 "${SCRIPT_DIR}/validate_workflow.py"; then
    echo "[PASS] GitHub Actions workflow validation"
else
    echo "[FAIL] GitHub Actions workflow validation"
    FAIL_COUNT=$((FAIL_COUNT + 1))
fi

if git -C "${PROJECT_DIR}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if git -C "${PROJECT_DIR}" diff --check -- .; then
        echo "[PASS] git diff --check"
    else
        echo "[FAIL] git diff --check"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
else
    echo "[WARN] Project is not inside a Git worktree; git diff --check skipped."
fi

echo
if (( FAIL_COUNT > 0 )); then
    echo "Result: FAIL (${FAIL_COUNT} checks failed)"
    exit 1
fi

echo "Result: PASS"
