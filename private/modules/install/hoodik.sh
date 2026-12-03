#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=hoodik-${V}-arm64.tar.gz
cd /home/ai/build
WGET https://github.com/hudikhq/hoodik/releases/download/v${V}/$FILE
tar -xzf $FILE -C /usr/local/bin hoodik
