SUMMARY = "Zale Raspberry Pi 5 product package groups"
DESCRIPTION = "Groups the runtime Driver stack, product identity, hardware tests, and reusable boot-validation framework used by zale-rpi5-image."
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

RDEPENDS:${PN} = " \
    ${PN}-runtime \
    ${PN}-validation \
"

RDEPENDS:${PN}-runtime = " \
    kernel-module-rpi-button-input \
    zale-image-release \
"

RDEPENDS:${PN}-validation = " \
    rpi-button-test \
    zale-boot-validation \
"
