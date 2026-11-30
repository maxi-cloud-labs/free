#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://dl.deno.land/release/v2.6.4/deno-aarch64-unknown-linux-gnu.zip
unzip deno*.zip
mv deno /usr/local/bin
