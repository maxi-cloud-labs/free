#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# 2026.06.1 is the last release with a prebuilt arm64 binary
FILE=Noco-linux-arm64-${VERSION}
cd /home/ai/build
WGET https://github.com/nocodb/nocodb/releases/download/${VERSION}/Noco-linux-arm64 $FILE
mkdir -p $DIR
install -m 755 $FILE $DIR/nocodb
