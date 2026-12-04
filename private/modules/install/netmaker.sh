#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://github.com/gravitl/netmaker/releases/download/v1.8.0/nmctl-linux-arm64
install -m 755 nmctl-linux-arm64 /usr/local/bin/nmctl
