SUMMARY = "Git-sourced simple misc read/write kernel module"
DESCRIPTION = "Fetches the simple_misc_rw driver from a pinned commit in ZaleYu/rpi-linux-device-driver and builds it as an out-of-tree module."
SECTION = "kernel/modules"

LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://${WORKDIR}/git/LICENSE;md5=570a9b3749dd0463a1778803b12a6dce"

SRC_URI = " \
    git://github.com/ZaleYu/rpi-linux-device-driver.git;protocol=https;branch=main \
    file://0001-Makefile-support-Yocto-module-class.patch \
"

SRCREV = "f86f95d2aa062fc99313bbafa13b95e8312dc1f9"
PV = "1.0+git${SRCPV}"

# The upstream repository contains many independent driver projects.
# Select only the simple_misc_rw project as the module source directory.

S = "${WORKDIR}/git/simple_misc_rw"

inherit module

KERNEL_MODULE_AUTOLOAD += "simple_misc_rw_drv"
