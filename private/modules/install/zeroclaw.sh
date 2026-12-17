#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv -O zeroclaw-aarch64-unknown-linux-gnu.tar.gz https://github.com/zeroclaw-labs/zeroclaw/releases/download/v0.9.0/zeroclaw-aarch64-unknown-linux-gnu.tar.gz
tar -xpf zeroclaw-aarch64-unknown-linux-gnu.tar.gz
mv zeroclaw /usr/local/bin/
# Web dashboard is no longer embedded; /usr/share/zeroclawlabs/web/dist is one of the gateway's auto-detected paths
mkdir -p /usr/share/zeroclawlabs/web
mv web/dist /usr/share/zeroclawlabs/web/
