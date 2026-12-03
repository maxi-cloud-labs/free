#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://downloads.openobserve.ai/releases/o2-enterprise/v1.2.0/openobserve-ee-v1.2.0-linux-arm64.tar.gz
tar -xzf openobserve-ee-v1.2.0-linux-arm64.tar.gz
mv openobserve /usr/local/bin
