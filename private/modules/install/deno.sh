#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://dl.deno.land/release/v2.9.8/deno-aarch64-unknown-linux-gnu.zip
unzip -o deno*.zip
mv deno /usr/local/bin
