#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/gravitl/netmaker/releases/download/v1.4.0/nmctl-linux-arm64
chmod a+x nmctl-linux-arm64
mv nmctl-linux-arm64 /usr/local/bin/nmctl
