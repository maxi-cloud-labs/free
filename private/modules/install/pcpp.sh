#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Needed by the build of _core_ (lvgl)
cd /home/ai/build
WGET https://files.pythonhosted.org/packages/41/07/876153f611f2c610bdb8f706a5ab560d888c938ea9ea65ed18c374a9014a/pcpp-$VERSION.tar.gz
rm -rf pcpp-$VERSION
tar -xpf pcpp-$VERSION.tar.gz
cd pcpp-$VERSION
python3 setup.py install
