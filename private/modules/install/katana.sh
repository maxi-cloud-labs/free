#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/projectdiscovery/katana/releases/download/v1.3.0/katana_1.3.0_linux_arm64.zip
unzip katana*.zip
mv katana /usr/local/bin/
