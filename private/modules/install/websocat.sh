#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/vi/websocat/releases/download/v1.14.2/websocat.aarch64-unknown-linux-musl
chmod a+x websocat.aarch64-unknown-linux-musl
mv websocat.aarch64-unknown-linux-musl /usr/local/bin/websocat
