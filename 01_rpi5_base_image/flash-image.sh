#!/usr/bin/env bash

#
# Flash the generated Raspberry Pi 5 .wic.bz2 image to an SD card by using
# bmaptool.
#
# Usage:
#
#   ./flash-image.sh /dev/sdX
#   ./flash-image.sh /dev/sdX /path/to/image.wic.bz2
#
# WARNING:
#   Every partition and all data on the selected block device will be erased.
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/environment.conf"

if [[ ! -f "${CONFIG_FILE}" ]]; then
    echo "ERROR: Cannot find ${CONFIG_FILE}" >&2
    exit 1
fi

# shellcheck source=environment.conf
source "${CONFIG_FILE}"

DEVICE="${1:-}"
IMAGE_PATH="${2:-}"

usage()
{
    cat <<'USAGE'
Usage:
    ./flash-image.sh /dev/sdX [image.wic.bz2]

Examples:
    ./flash-image.sh /dev/sdb
    ./flash-image.sh /dev/sdb /path/to/core-image-base.wic.bz2

The first argument must be a whole removable-disk device, not a partition.
USAGE
}

if [[ -z "${DEVICE}" ]]; then
    usage
    exit 1
fi

if ! command -v bmaptool >/dev/null 2>&1; then
    echo "ERROR: bmaptool is not installed." >&2
    echo "Install it on Ubuntu with:" >&2
    echo "    sudo apt-get install bmap-tools" >&2
    exit 1
fi

if [[ ! -b "${DEVICE}" ]]; then
    echo "ERROR: Not a block device: ${DEVICE}" >&2
    exit 1
fi

DEVICE_TYPE="$(lsblk -dn -o TYPE "${DEVICE}" 2>/dev/null || true)"

if [[ "${DEVICE_TYPE}" != "disk" ]]; then
    echo "ERROR: ${DEVICE} is not a whole-disk device." >&2
    echo "Use a device such as /dev/sdb, not /dev/sdb1." >&2
    exit 1
fi

if [[ -z "${IMAGE_PATH}" ]]; then
    mapfile -t IMAGE_CANDIDATES < <(
        find -L "${DEPLOY_DIR}" \
            -maxdepth 1 \
            -type f \
            -name "${IMAGE_RECIPE}-${MACHINE}*.wic.bz2" \
            -printf '%T@ %p\n' 2>/dev/null |
            sort -nr |
            awk '{ $1=""; sub(/^ /, ""); print }'
    )

    if [[ "${#IMAGE_CANDIDATES[@]}" -eq 0 ]]; then
        echo "ERROR: No .wic.bz2 image was found in:" >&2
        echo "       ${DEPLOY_DIR}" >&2
        exit 1
    fi

    IMAGE_PATH="${IMAGE_CANDIDATES[0]}"
fi

IMAGE_PATH="$(readlink -f "${IMAGE_PATH}")"

if [[ ! -f "${IMAGE_PATH}" ]]; then
    echo "ERROR: Image does not exist: ${IMAGE_PATH}" >&2
    exit 1
fi

if [[ "${IMAGE_PATH}" != *.wic.bz2 ]]; then
    echo "ERROR: Expected a .wic.bz2 image: ${IMAGE_PATH}" >&2
    exit 1
fi

BMAP_PATH="${IMAGE_PATH%.bz2}.bmap"

if [[ ! -f "${BMAP_PATH}" ]]; then
    echo "ERROR: Matching bmap file was not found:" >&2
    echo "       ${BMAP_PATH}" >&2
    echo "Run validation/validate-artifacts.sh before flashing." >&2
    exit 1
fi

MOUNTED_ENTRIES="$({ lsblk -nrpo NAME,MOUNTPOINT "${DEVICE}" || true; } |
    awk 'NF >= 2 && $2 != "" { print }')"

if [[ -n "${MOUNTED_ENTRIES}" ]]; then
    echo "ERROR: One or more partitions on ${DEVICE} are mounted:" >&2
    echo "${MOUNTED_ENTRIES}" >&2
    echo >&2
    echo "Unmount every listed partition before flashing." >&2
    exit 1
fi

if lsblk -nrpo MOUNTPOINT "${DEVICE}" 2>/dev/null |
        grep -Eq '^/(|boot|boot/efi)$'; then
    echo "ERROR: Refusing to overwrite a device used by the running system." >&2
    exit 1
fi

echo "============================================================"
echo "SD Card Flash Confirmation"
echo "============================================================"
echo
echo "Image:"
echo "    ${IMAGE_PATH}"
echo
echo "Bmap:"
echo "    ${BMAP_PATH}"
echo
echo "Destination device:"
echo "    ${DEVICE}"
echo
echo "Device information:"
lsblk -o NAME,MODEL,SIZE,TYPE,FSTYPE,MOUNTPOINTS "${DEVICE}"
echo
echo "WARNING: ALL DATA ON ${DEVICE} WILL BE ERASED."
echo

read -r -p "Type the complete device path '${DEVICE}' to continue: " CONFIRM_DEVICE

if [[ "${CONFIRM_DEVICE}" != "${DEVICE}" ]]; then
    echo "Confirmation did not match. Flashing cancelled."
    exit 1
fi

echo
echo "Flashing image..."
sudo bmaptool copy --bmap "${BMAP_PATH}" "${IMAGE_PATH}" "${DEVICE}"
sync

echo
echo "============================================================"
echo "Image flashing completed"
echo "============================================================"
echo
echo "Remove the SD card safely, insert it into the Raspberry Pi 5,"
echo "and continue with validation/boot-validation-checklist.md."
