#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=listmonk_${V}_linux_arm64.tar.gz
cd /home/ai/build
WGET https://github.com/knadh/listmonk/releases/download/v${V}/$FILE
tar -xzf $FILE -C /usr/local/bin listmonk
