#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll https://github.com/jmbannon/ytdl-sub/releases/download/2026.01.13/ytdl-sub_aarch64
chmod +x ytdl-sub_aarch64
mv ytdl-sub_aarch64 /usr/local/bin/ytdl-sub
