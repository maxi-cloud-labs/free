#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv --show-progress --progress=bar:force:noscroll https://github.com/RightNow-AI/openfang/releases/download/v0.5.6/openfang-aarch64-unknown-linux-gnu.tar.gz
tar -xpf openfang-aarch64-unknown-linux-gnu.tar.gz
mv openfang /usr/local/bin/
