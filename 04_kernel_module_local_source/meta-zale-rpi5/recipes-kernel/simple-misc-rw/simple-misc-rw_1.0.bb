SUMMARY = "Simple misc read/write out-of-tree kernel module"
DESCRIPTION = "A software-only misc character driver used to demonstrate local-source out-of-tree kernel-module packaging with Yocto."
SECTION = "kernel/modules"

LICENSE = "GPL-2.0-only"
LIC_FILES_CHKSUM = "file://simple_misc_rw_drv.c;beginline=1;endline=1;md5=fcab174c20ea2e2bc0be64b493708266"

SRC_URI = " \
    file://simple_misc_rw_drv.c \
    file://Makefile \
"

S = "${WORKDIR}"

inherit module

#
# The module name uses underscores because it must match the .ko basename and
# the name accepted by modprobe. Yocto creates the boot-time modules-load.d
# configuration when the module package is installed in an image.
#

KERNEL_MODULE_AUTOLOAD += "simple_misc_rw_drv"
