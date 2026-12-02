#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://github.com/fatedier/frp/releases/download/v0.72.0/frp_0.72.0_linux_arm64.tar.gz
tar -xpf frp_*_linux_arm64.tar.gz
mkdir /usr/local/modules/frp
mv frp_*_linux_arm64/frpc /usr/local/modules/frp
