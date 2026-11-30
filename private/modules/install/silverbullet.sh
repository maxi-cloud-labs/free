#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv --show-progress --progress=bar:force:noscroll https://github.com/silverbulletmd/silverbullet/releases/download/2.5.2/silverbullet-server-linux-aarch64.zip
unzip silverbullet-server-linux-aarch64.zip -d /usr/local/bin
