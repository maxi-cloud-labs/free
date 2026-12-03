#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/Radarr/Radarr/releases/download/v7.0.3.10918/Radarr.master.7.0.3.10918.linux-core-arm64.tar.gz
tar -xzf Radarr*linux*.tar.gz
mv Radarr /usr/local/modules/radarr
