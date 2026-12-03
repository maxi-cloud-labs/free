#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=writefreely_${V}_linux_arm64.tar.gz
cd /home/ai/build
WGET https://github.com/writefreely/writefreely/releases/download/v${V}/$FILE
rm -rf $DIR
tar -xzf $FILE -C /usr/local/modules
