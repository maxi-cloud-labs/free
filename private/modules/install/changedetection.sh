#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libxslt1-dev libxml2-dev
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s
$DIR/bin/pip install changedetection.io==$VERSION
