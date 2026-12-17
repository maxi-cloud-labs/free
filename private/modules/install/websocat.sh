#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv -O websocat.aarch64-unknown-linux-musl https://github.com/vi/websocat/releases/download/v1.14.2/websocat.aarch64-unknown-linux-musl
install -m 755 websocat.aarch64-unknown-linux-musl /usr/local/bin/websocat
