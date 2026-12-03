#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=gotify-linux-arm64-${VERSION}.zip
cd /home/ai/build
WGET https://github.com/gotify/server/releases/download/${VERSION}/gotify-linux-arm64.zip $FILE
unzip -o -d /tmp/gotify $FILE
install -m 755 /tmp/gotify/gotify-linux-arm64 /usr/local/bin/gotify
rm -rf /tmp/gotify
