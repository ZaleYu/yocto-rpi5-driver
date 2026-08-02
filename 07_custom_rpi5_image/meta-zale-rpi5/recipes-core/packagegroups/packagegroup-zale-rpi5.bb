SUMMARY = "Zale Raspberry Pi 5 product package groups"
DESCRIPTION = "Groups the runtime Driver stack, product identity, and validation tools used by zale-rpi5-image."
LICENSE = "MIT"

#
# This packagegroup depends on a machine-specific kernel-module package.
# PACKAGE_ARCH must therefore be set before inheriting packagegroup.
#

PACKAGE_ARCH = "${MACHINE_ARCH}"

inherit packagegroup

PACKAGES = " \
    ${PN} \
    ${PN}-runtime \
    ${PN}-validation \
"

#
# The top-level packagegroup is the single package selected by the custom image.
# It composes smaller functional groups so the product content remains easy to
# inspect and extend.
#

RDEPENDS:${PN} = " \
    ${PN}-runtime \
    ${PN}-validation \
"

#
# Runtime content required for the product to expose the GPIO button Driver and
# identify the generated image.
#

RDEPENDS:${PN}-runtime = " \
    kernel-module-rpi-button-input \
    zale-image-release \
"

#
# Validation content used to prove Device Tree, module, input subsystem, systemd,
# and physical button integration on the target.
#

RDEPENDS:${PN}-validation = " \
    rpi-button-test \
"
