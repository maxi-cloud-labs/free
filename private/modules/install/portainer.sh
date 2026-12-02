#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://github.com/portainer/portainer/releases/download/2.45.4/portainer-2.45.4-linux-arm64.tar.gz
tar -xpf portainer*
mv portainer /usr/local/modules/
