#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Go binary of the release (MatriX: the stable line)
cd /home/ai/build
WGET https://github.com/YouROK/TorrServer/releases/download/${VERSION}/TorrServer-linux-arm64 TorrServer-linux-arm64-${VERSION}
rm -rf $DIR
mkdir -p $DIR
cp TorrServer-linux-arm64-${VERSION} $DIR/TorrServer
chmod 755 $DIR/TorrServer
