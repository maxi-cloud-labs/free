#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The pypi wheel (manylinux aarch64, with the studio UI served at /studio) in a venv of the system python
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s
$DIR/bin/pip install "openviking==${VERSION}" || exit 1
