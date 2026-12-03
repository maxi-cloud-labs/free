#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=kopia-${V}-linux-arm64.tar.gz
cd /home/ai/build
WGET https://github.com/kopia/kopia/releases/download/v${V}/$FILE
tar -xzf $FILE -C /usr/local/bin --strip-components=1 kopia-${V}-linux-arm64/kopia
