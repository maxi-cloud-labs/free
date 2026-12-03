#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/gravitl/netmaker/releases/download/v1.8.0/nmctl-linux-arm64
chmod a+x nmctl-linux-arm64
mv nmctl-linux-arm64 /usr/local/bin/nmctl
