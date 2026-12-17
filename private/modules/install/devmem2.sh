#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv -O devmem2.c https://bootlin.com/pub/mirror/devmem2.c
gcc -o /usr/local/bin/devmem2 devmem2.c
