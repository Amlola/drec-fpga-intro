#include <linux/fs.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/slab.h>
#include <linux/uaccess.h>
#include <linux/vmalloc.h>

#include "cmds.h"

static long alloc_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
    gfp_t flags = GFP_KERNEL | __GFP_NOWARN | __GFP_NORETRY;
    __u64 size;
    void *ptr;

    if (cmd != TRY_KMALLOC && cmd != TRY_VMALLOC) {
        return -ENOTTY;
    }

    if (get_user(size, (__u64 __user *)arg)) {
        return -EFAULT;
    }

    if (!size || size > SIZE_MAX) {
        return -EINVAL;
    }

    if (cmd == TRY_KMALLOC) {
        ptr = kmalloc(size, flags);
    } else {
        ptr = __vmalloc(size, flags);
    }

    if (!ptr) {
        return -ENOMEM;
    }

    kvfree(ptr);

    return 0;
}

static const struct file_operations alloc_fops = {
    .owner = THIS_MODULE,
    .unlocked_ioctl = alloc_ioctl,
    .compat_ioctl = compat_ptr_ioctl,
};

static struct miscdevice alloc_dev = {
    .minor = MISC_DYNAMIC_MINOR,
    .name = KBUILD_MODNAME,
    .fops = &alloc_fops,
    .mode = 0600,
};

module_misc_device(alloc_dev);

MODULE_LICENSE("GPL");
