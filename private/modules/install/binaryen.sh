#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install binaryen
cd /home/ai/build
mkdir binaryen
cd binaryen
wget -nv --show-progress --progress=bar:force:noscroll https://raw.githubusercontent.com/extism/js-pdk/main/install.sh
bash install.sh
