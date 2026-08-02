#
# Reuse the proven core-image-base definition and add product-specific content.
#

require recipes-core/images/core-image-base.bb

SUMMARY = "Custom Raspberry Pi 5 image with Zale Driver integration"
DESCRIPTION = "A console product image based on core-image-base that integrates the Zale Raspberry Pi GPIO button Driver, Device Tree overlay, validation tools, and image identity package."
LICENSE = "MIT"

#
# The package selection is part of version-controlled image metadata rather
# than a local.conf IMAGE_INSTALL override.
#

IMAGE_INSTALL:append = " packagegroup-zale-rpi5"

#
# The Device Tree overlay recipe deploys rpi-button.dtbo into DEPLOY_DIR.
# Make the WIC image wait for that deploy task and copy the overlay into the
# Raspberry Pi FAT boot partition.
#

do_image_wic[depends] += "rpi-button-overlay:do_deploy"
IMAGE_BOOT_FILES:append = " rpi-button.dtbo;overlays/rpi-button.dtbo"

#
# Reserve a small amount of extra root-filesystem space for logs, validation
# evidence, and later development exercises.
#

IMAGE_ROOTFS_EXTRA_SPACE:append = " + 32768"
