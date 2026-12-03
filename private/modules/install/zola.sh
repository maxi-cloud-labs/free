#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=zola-${VERSION}-aarch64-unknown-linux-gnu.tar.gz
cd /home/ai/build
WGET https://github.com/getzola/zola/releases/download/${VERSION}/$FILE
tar -xzf $FILE -C /usr/local/bin zola
