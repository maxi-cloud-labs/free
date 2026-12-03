#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=gitea-${V}-linux-arm64
cd /home/ai/build
WGET https://github.com/go-gitea/gitea/releases/download/v${V}/$FILE
install -m 755 $FILE /usr/local/bin/gitea
