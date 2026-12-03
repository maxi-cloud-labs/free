#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://go.dev/dl/go1.27.4.linux-arm64.tar.gz
rm -rf /usr/local/go
tar -C /usr/local -xzf go1.27.4.linux-arm64.tar.gz
ln -sf /usr/local/go/bin/go /usr/local/bin
ln -sf /usr/local/go/bin/gofmt /usr/local/bin
