#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include "cmds.h"

static int find_limit(int fd, unsigned int cmd)
{
    long page = sysconf(_SC_PAGESIZE);
    long high = sysconf(_SC_PHYS_PAGES);
    long low = 0;

    if (page <= 0 || high <= 0) {
        fprintf(stderr, "Cannot determine memory size\n");
        return 1;
    }

    while (low < high) {
        long pages = low + (high - low + 1) / 2;
        __u64 size = (__u64)pages * page;

        if (ioctl(fd, cmd, &size) == 0) {
            low = pages;
        } else if (errno == ENOMEM) {
            high = pages - 1;
        } else {
            perror("ioctl");
            return 1;
        }
    }

    __u64 bytes = (__u64)low * page;
    
    printf("%s max: %llu bytes (%llu KiB, %.2f MiB)\n",
           cmd == TRY_KMALLOC ? "kmalloc" : "vmalloc",
           bytes, bytes / 1024, bytes / 1048576.0);

    return 0;
}

int main(int argc, char **argv)
{
    unsigned int cmd = 0;
    __u64 size = 0;
    int fd;
    int ret;

    if (argc == 3) {
        if (!strcmp(argv[1], "kmalloc"))
            cmd = TRY_KMALLOC;
        else if (!strcmp(argv[1], "vmalloc"))
            cmd = TRY_VMALLOC;
    }

    if (argc != 1 && !cmd) {
        fprintf(stderr, "Usage: %s [kmalloc|vmalloc bytes|max]\n", argv[0]);
        return 1;
    }

    if (argc == 3 && strcmp(argv[2], "max")) {
        errno = 0;
        size = strtoull(argv[2], NULL, 10);
        if (errno || !size || strspn(argv[2], "0123456789") != strlen(argv[2])) {
            fprintf(stderr, "Invalid size\n");
            return 1;
        }
    }

    fd = open("/dev/alloc", O_RDWR);

    if (fd < 0) {
        perror("/dev/alloc");
        return 1;
    }

    if (argc == 1) {
        ret = find_limit(fd, TRY_KMALLOC);
        ret |= find_limit(fd, TRY_VMALLOC);
    } else if (!size) {
        ret = find_limit(fd, cmd);
    } else {
        ret = ioctl(fd, cmd, &size);
        if (ret < 0)
            perror(argv[1]);
        else
            printf("%s: %llu bytes OK\n", argv[1], size);
    }

    close(fd);

    return ret != 0;
}
