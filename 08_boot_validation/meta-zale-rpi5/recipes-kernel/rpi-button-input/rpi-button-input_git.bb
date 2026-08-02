SUMMARY = "Raspberry Pi GPIO button input Driver"
DESCRIPTION = "Fetches the rpi_button_input platform Driver from a pinned Git commit and builds it as an out-of-tree module for Raspberry Pi 5."
SECTION = "kernel/modules"

LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://${WORKDIR}/git/LICENSE;md5=570a9b3749dd0463a1778803b12a6dce"

SRC_URI = " \
    git://github.com/ZaleYu/rpi-linux-device-driver.git;protocol=https;branch=main \
    file://0001-Makefile-support-Yocto-module-class.patch \
    file://0002-platform-driver-use-remove-new-for-linux-6.6.patch \
"

SRCREV = "f86f95d2aa062fc99313bbafa13b95e8312dc1f9"
PV = "1.0+git${SRCPV}"

#
# The upstream Git repository contains many independent Driver projects.
# Select only the basic GPIO/input button project.
#

S = "${WORKDIR}/git/rpi_button_input"

inherit module

#
# rpi_button_input.ko is split into:
#
#   kernel-module-rpi-button-input
#
# Installing that package also creates a modules-load.d entry so systemd loads
# the module during boot.
#

KERNEL_MODULE_AUTOLOAD += "rpi_button_input"

COMPATIBLE_MACHINE = "^raspberrypi5$"
