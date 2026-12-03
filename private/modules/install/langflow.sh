#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s
$DIR/bin/pip install uv
$DIR/bin/uv pip install --python $DIR/bin/python langflow==$VERSION
