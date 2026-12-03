#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://dl.deno.land/release/v2.9.8/deno-aarch64-unknown-linux-gnu.zip
unzip deno*.zip
mv deno /usr/local/bin
