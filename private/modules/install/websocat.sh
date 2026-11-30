#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/vi/websocat/releases/download/v1.14.2/websocat.aarch64-unknown-linux-musl
chmod a+x websocat.aarch64-unknown-linux-musl
mv websocat.aarch64-unknown-linux-musl /usr/local/bin/websocat
