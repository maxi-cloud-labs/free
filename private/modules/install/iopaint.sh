#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s -v 3.11
$DIR/bin/pip install iopaint==$VERSION
