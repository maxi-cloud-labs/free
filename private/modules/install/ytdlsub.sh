#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/jmbannon/ytdl-sub/releases/download/2026.11.26/ytdl-sub_aarch64
chmod +x ytdl-sub_aarch64
mv ytdl-sub_aarch64 /usr/local/bin/ytdl-sub
