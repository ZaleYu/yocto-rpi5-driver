#!/usr/bin/env bash

#
# Validate custom-layer, recipe, systemd configuration, and unit metadata.
#
# Usage:
#
#   ./validation/validate-service-metadata.sh
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${PROJECT_DIR}/environment.conf"
OUTPUT_DIR="${SCRIPT_DIR}/output"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=../environment.conf
source "${CONFIG_FILE}"

if [[ ! -f "${POKY_DIR}/oe-init-build-env" ]]; then
    echo "ERROR: Poky source tree is missing." >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

if [[ ! -f "${BUILD_DIR}/conf/bblayers.conf" ||
      ! -f "${BUILD_DIR}/conf/local.conf" ]]; then
    echo "ERROR: Build configuration is missing." >&2
    echo "Run ./setup-workspace.sh first." >&2
    exit 1
fi

mkdir -p "${OUTPUT_DIR}"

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

REPORT_FILE="${OUTPUT_DIR}/service-metadata-validation.txt"
exec > >(tee "${REPORT_FILE}") 2>&1

echo "systemd Service Metadata Validation"
echo "==================================="
echo

LAYER_CONF="${CUSTOM_LAYER_DIR}/conf/layer.conf"
RECIPE_PATH="$(
    find "${CUSTOM_LAYER_DIR}" \
        -type f \
        -name "${APPLICATION_RECIPE}_${APPLICATION_VERSION}.bb" \
        -print \
        -quit
)"
SOURCE_PATH="$(
    find "${CUSTOM_LAYER_DIR}" \
        -type f \
        -name "${APPLICATION_BINARY}.c" \
        -print \
        -quit
)"
SERVICE_PATH="$(
    find "${CUSTOM_LAYER_DIR}" \
        -type f \
        -name "${SERVICE_NAME}" \
        -print \
        -quit
)"

if [[ -f "${LAYER_CONF}" ]]; then
    pass "layer.conf exists."
else
    fail "layer.conf is missing."
fi

if [[ -f "${LAYER_CONF}" ]] &&
        grep -Eq \
            'LAYERSERIES_COMPAT_zale-rpi5[[:space:]]*=[[:space:]]*"scarthgap"' \
            "${LAYER_CONF}"; then
    pass "Layer declares Scarthgap compatibility."
else
    fail "Layer does not declare Scarthgap compatibility."
fi

if [[ -n "${RECIPE_PATH}" && -f "${RECIPE_PATH}" ]]; then
    pass "Recipe exists: ${RECIPE_PATH}"
else
    fail "Stage 3 recipe was not found."
fi

if [[ -n "${SOURCE_PATH}" && -f "${SOURCE_PATH}" ]]; then
    pass "Application source exists: ${SOURCE_PATH}"
else
    fail "Application source was not found."
fi

if [[ -n "${SERVICE_PATH}" && -f "${SERVICE_PATH}" ]]; then
    pass "Service source exists: ${SERVICE_PATH}"
else
    fail "Service source was not found."
fi

if [[ -n "${RECIPE_PATH}" ]] &&
        grep -Eq '^inherit .*systemd' "${RECIPE_PATH}"; then
    pass "Recipe inherits the systemd class."
else
    fail "Recipe does not inherit the systemd class."
fi

if [[ -n "${RECIPE_PATH}" ]] &&
        grep -Eq '^inherit .*features_check' "${RECIPE_PATH}"; then
    pass "Recipe inherits the features_check class."
else
    fail "Recipe does not inherit the features_check class."
fi

if [[ -n "${RECIPE_PATH}" ]] &&
        grep -Eq \
            '^REQUIRED_DISTRO_FEATURES[[:space:]]*=[[:space:]]*"systemd"' \
            "${RECIPE_PATH}"; then
    pass "Recipe requires the systemd distro feature."
else
    fail "Recipe does not require the systemd distro feature."
fi

if [[ -n "${RECIPE_PATH}" ]] &&
        grep -Eq \
            '^SYSTEMD_SERVICE:\$\{PN\}[[:space:]]*=[[:space:]]*"zale-hello\.service"' \
            "${RECIPE_PATH}"; then
    pass "SYSTEMD_SERVICE associates the service with the main package."
else
    fail "SYSTEMD_SERVICE is missing or incorrect."
fi

if [[ -n "${RECIPE_PATH}" ]] &&
        grep -Eq \
            '^SYSTEMD_AUTO_ENABLE[[:space:]]*=[[:space:]]*"enable"' \
            "${RECIPE_PATH}"; then
    pass "Recipe requests automatic service enablement."
else
    fail "SYSTEMD_AUTO_ENABLE is missing or incorrect."
fi

if [[ -n "${SERVICE_PATH}" ]] &&
        grep -Fq \
            'ExecStart=/usr/bin/zale-hello --service-start' \
            "${SERVICE_PATH}"; then
    pass "Service ExecStart is correct."
else
    fail "Service ExecStart is missing or incorrect."
fi

if [[ -n "${SERVICE_PATH}" ]] &&
        grep -Fq \
            'ExecStop=/usr/bin/zale-hello --service-stop' \
            "${SERVICE_PATH}"; then
    pass "Service ExecStop is correct."
else
    fail "Service ExecStop is missing or incorrect."
fi

if [[ -n "${SERVICE_PATH}" ]] &&
        grep -Fq 'Type=oneshot' "${SERVICE_PATH}" &&
        grep -Fq 'RemainAfterExit=yes' "${SERVICE_PATH}"; then
    pass "Service uses oneshot with RemainAfterExit."
else
    fail "Service oneshot state configuration is incomplete."
fi

if [[ -n "${SERVICE_PATH}" ]] &&
        grep -Fq "WantedBy=${SERVICE_TARGET}" "${SERVICE_PATH}"; then
    pass "Service is installable under ${SERVICE_TARGET}."
else
    fail "Service WantedBy target is missing or incorrect."
fi

if grep -Eq \
        '^INIT_MANAGER[[:space:]]*=[[:space:]]*"systemd"' \
        "${BUILD_DIR}/conf/local.conf"; then
    pass "Build configuration selects systemd."
else
    fail "Build configuration does not select systemd."
fi

# shellcheck disable=SC1091
source "${POKY_DIR}/oe-init-build-env" "${BUILD_DIR}" >/dev/null

LAYERS_OUTPUT="$(bitbake-layers show-layers)"

if grep -Fq "${CUSTOM_LAYER_DIR}" <<< "${LAYERS_OUTPUT}"; then
    pass "BitBake configuration includes the custom layer."
else
    fail "BitBake configuration does not include the custom layer."
fi

RECIPES_OUTPUT="$(bitbake-layers show-recipes "${APPLICATION_RECIPE}")"

if grep -Fq "${APPLICATION_RECIPE}" <<< "${RECIPES_OUTPUT}"; then
    pass "BitBake discovers the application recipe."
else
    fail "BitBake does not discover the application recipe."
fi

RECIPE_ENV_FILE="$(mktemp)"
IMAGE_ENV_FILE="$(mktemp)"

cleanup()
{
    rm -f "${RECIPE_ENV_FILE}" "${IMAGE_ENV_FILE}"
}

trap cleanup EXIT

if bitbake -e "${APPLICATION_RECIPE}" > "${RECIPE_ENV_FILE}"; then
    pass "Application recipe metadata parses successfully."
else
    fail "Application recipe metadata parsing failed."
fi

if grep -Eq '^SYSTEMD_SERVICE="zale-hello\.service"' \
        "${RECIPE_ENV_FILE}"; then
    pass "Final recipe environment resolves SYSTEMD_SERVICE correctly."
else
    fail "Final recipe environment did not resolve SYSTEMD_SERVICE."
fi

if grep -Eq '^REQUIRED_DISTRO_FEATURES="systemd"' \
        "${RECIPE_ENV_FILE}"; then
    pass "Final recipe environment requires systemd."
else
    fail "Final recipe environment does not require systemd."
fi

if bitbake -e "${IMAGE_RECIPE}" > "${IMAGE_ENV_FILE}"; then
    pass "Image metadata parses successfully."
else
    fail "Image metadata parsing failed."
fi

if grep -Eq '^INIT_MANAGER="systemd"' "${IMAGE_ENV_FILE}"; then
    pass "Final image environment selects systemd."
else
    fail "Final image environment does not select systemd."
fi

if grep -Eq '^DISTRO_FEATURES="[^"]*systemd[^"]*"' \
        "${IMAGE_ENV_FILE}"; then
    pass "Final image environment contains systemd in DISTRO_FEATURES."
else
    fail "Final image environment does not contain systemd."
fi

echo
echo "Summary"
echo "-------"
echo
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"

if (( FAIL_COUNT > 0 )); then
    echo
    echo "Result: FAIL"
    exit 1
fi

echo
echo "Result: PASS"
exit 0
