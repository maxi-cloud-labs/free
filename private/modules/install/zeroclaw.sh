#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://github.com/zeroclaw-labs/zeroclaw/releases/download/v0.9.0/zeroclaw-aarch64-unknown-linux-gnu.tar.gz
tar -xpf zeroclaw-aarch64-unknown-linux-gnu.tar.gz
mv zeroclaw /usr/local/bin/
# Web dashboard is no longer embedded; /usr/share/zeroclawlabs/web/dist is one of the gateway's auto-detected paths
mkdir -p /usr/share/zeroclawlabs/web
mv web/dist /usr/share/zeroclawlabs/web/
