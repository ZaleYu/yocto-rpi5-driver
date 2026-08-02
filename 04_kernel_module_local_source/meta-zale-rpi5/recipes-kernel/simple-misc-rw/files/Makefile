# Makefile for the simple_misc_rw_drv out-of-tree Linux kernel module.
#
# Yocto's module class passes KERNEL_SRC for the target kernel. The fallback
# supports a normal native module build outside Yocto when matching kernel
# headers are installed.

obj-m := simple_misc_rw_drv.o

KERNEL_SRC ?= /lib/modules/$(shell uname -r)/build
MODULE_DIR := $(shell pwd)

.PHONY: all modules_install clean

all:
	$(MAKE) -C $(KERNEL_SRC) M=$(MODULE_DIR) modules

modules_install:
	$(MAKE) -C $(KERNEL_SRC) M=$(MODULE_DIR) modules_install

clean:
	$(MAKE) -C $(KERNEL_SRC) M=$(MODULE_DIR) clean
