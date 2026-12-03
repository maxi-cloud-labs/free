#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=memos_${VERSION}_linux_arm64.tar.gz
cd /home/ai/build
WGET https://github.com/usememos/memos/releases/download/${VERSION}/$FILE
tar -xzf $FILE -C /usr/local/bin memos
