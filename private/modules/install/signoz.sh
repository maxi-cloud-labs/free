#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/SigNoz/signoz/releases/download/v0.108.0/signoz-community_linux_arm64.tar.gz
tar -xpf signoz-community_linux_arm64.tar.gz
mv signoz-community_linux_arm64 /usr/local/modules/signoz
