#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/Prowlarr/Prowlarr/releases/download/v3.1.0.5799/Prowlarr.master.3.1.0.5799.linux-core-arm64.tar.gz
tar -xzf Prowlarr*linux*.tar.gz
mv Prowlarr /usr/local/modules/prowlarr
