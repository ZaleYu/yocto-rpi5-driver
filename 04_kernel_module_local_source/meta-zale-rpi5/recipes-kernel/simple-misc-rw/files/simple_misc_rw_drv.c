// SPDX-License-Identifier: GPL-2.0-only

/*
 * simple_misc_rw_drv.c
 *
 * Purpose
 *
 * Demonstrate a small software-only Linux misc character driver that can be
 * packaged as an out-of-tree kernel module by Yocto.
 *
 * Learning flow:
 *
 *      module load
 *          |
 *          v
 *      misc_register()
 *          |
 *          v
 *      /dev/simple_misc_rw
 *          |
 *          +-- write() copies data from user space
 *          |
 *          '-- read() copies data back to user space
 *
 * The driver does not require GPIO, IRQ, Device Tree, I2C, SPI, or any other
 * physical peripheral.
 */

#include <linux/fs.h>
#include <linux/init.h>
#include <linux/kernel.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include <linux/string.h>
#include <linux/uaccess.h>

#define DEVICE_NAME        "simple_misc_rw"
#define DRIVER_BUFFER_SIZE 256

static char kernel_buffer[DRIVER_BUFFER_SIZE];
static size_t data_len;
static DEFINE_MUTEX(buffer_lock);

static int simple_misc_open(struct inode *inode, struct file *file)
{
    (void)inode;
    (void)file;

    pr_info("simple_misc_rw: device opened\n");
    return 0;
}

static int simple_misc_release(struct inode *inode, struct file *file)
{
    (void)inode;
    (void)file;

    pr_info("simple_misc_rw: device closed\n");
    return 0;
}

static ssize_t simple_misc_read(struct file *file,
                                char __user *user_buffer,
                                size_t count,
                                loff_t *ppos)
{
    size_t bytes_available;
    size_t bytes_to_read;

    (void)file;

    if (count == 0)
        return 0;

    mutex_lock(&buffer_lock);

    if (*ppos >= data_len) {
        mutex_unlock(&buffer_lock);
        return 0;
    }

    bytes_available = data_len - *ppos;
    bytes_to_read = min(count, bytes_available);

    if (copy_to_user(user_buffer,
                     kernel_buffer + *ppos,
                     bytes_to_read)) {
        mutex_unlock(&buffer_lock);
        return -EFAULT;
    }

    *ppos += bytes_to_read;

    pr_info("simple_misc_rw: read %zu bytes\n", bytes_to_read);

    mutex_unlock(&buffer_lock);
    return bytes_to_read;
}

static ssize_t simple_misc_write(struct file *file,
                                 const char __user *user_buffer,
                                 size_t count,
                                 loff_t *ppos)
{
    size_t bytes_to_write;

    (void)file;
    (void)ppos;

    if (count == 0)
        return 0;

    if (count >= DRIVER_BUFFER_SIZE) {
        pr_err("simple_misc_rw: input too large, max=%d bytes\n",
               DRIVER_BUFFER_SIZE - 1);
        return -EINVAL;
    }

    bytes_to_write = count;

    mutex_lock(&buffer_lock);
    memset(kernel_buffer, 0, sizeof(kernel_buffer));

    if (copy_from_user(kernel_buffer,
                       user_buffer,
                       bytes_to_write)) {
        mutex_unlock(&buffer_lock);
        return -EFAULT;
    }

    data_len = bytes_to_write;

    pr_info("simple_misc_rw: wrote %zu bytes, data=\"%s\"\n",
            bytes_to_write,
            kernel_buffer);

    mutex_unlock(&buffer_lock);
    return bytes_to_write;
}

static const struct file_operations simple_misc_fops = {
    .owner = THIS_MODULE,
    .open = simple_misc_open,
    .release = simple_misc_release,
    .read = simple_misc_read,
    .write = simple_misc_write,
};

static struct miscdevice simple_misc_device = {
    .minor = MISC_DYNAMIC_MINOR,
    .name = DEVICE_NAME,
    .fops = &simple_misc_fops,
    .mode = 0666,
};

static int __init simple_misc_init(void)
{
    int ret;

    memset(kernel_buffer, 0, sizeof(kernel_buffer));
    data_len = 0;

    ret = misc_register(&simple_misc_device);
    if (ret) {
        pr_err("simple_misc_rw: failed to register misc device, ret=%d\n",
               ret);
        return ret;
    }

    pr_info("simple_misc_rw: module loaded\n");
    pr_info("simple_misc_rw: created /dev/%s\n", DEVICE_NAME);
    pr_info("simple_misc_rw: misc minor=%d\n", simple_misc_device.minor);

    return 0;
}

static void __exit simple_misc_exit(void)
{
    misc_deregister(&simple_misc_device);
    pr_info("simple_misc_rw: module unloaded\n");
}

module_init(simple_misc_init);
module_exit(simple_misc_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Zale Study Example");
MODULE_DESCRIPTION("Simple misc read/write software-only learning driver");
MODULE_VERSION("1.0");
