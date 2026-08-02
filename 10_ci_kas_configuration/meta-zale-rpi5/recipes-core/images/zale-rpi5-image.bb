#
# Reuse the proven core-image-base definition and add product-specific content.
#

require recipes-core/images/core-image-base.bb

SUMMARY = "Custom Raspberry Pi 5 image with boot validation"
DESCRIPTION = "A console image that integrates the GPIO button Driver, Device Tree overlay, product identity, test tools, and automatic boot-validation framework."
LICENSE = "MIT"

IMAGE_INSTALL:append = " packagegroup-zale-rpi5"

#
# Ensure the custom overlay is deployed before WIC construction and copy it
# into the Raspberry Pi FAT boot partition.
#

do_image_wic[depends] += "rpi-button-overlay:do_deploy"
IMAGE_BOOT_FILES:append = " rpi-button.dtbo;overlays/rpi-button.dtbo"

#
# Reserve space for persistent validation reports, diagnostics, and logs.
#

IMAGE_ROOTFS_EXTRA_SPACE:append = " + 65536"
