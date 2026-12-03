#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/portainer/portainer/releases/download/2.45.4/portainer-2.45.4-linux-arm64.tar.gz
tar -xpf portainer*
mv portainer /usr/local/modules/
