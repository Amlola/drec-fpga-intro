obj-m := alloc.o

KERNELDIR ?= /lib/modules/$(shell uname -r)/build

.PHONY: all module clean

all: module test

module:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) modules

test: test.c cmds.h
	$(CC) $(CFLAGS) -Wall -Wextra test.c -o test $(LDFLAGS)

clean:
	$(MAKE) -C $(KERNELDIR) M=$(CURDIR) clean
	rm -f test
