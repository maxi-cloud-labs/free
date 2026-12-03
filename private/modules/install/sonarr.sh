#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/Sonarr/Sonarr/releases/download/v4.0.20.3014/Sonarr.main.4.0.20.3014.linux-arm64.tar.gz
tar -xzf Sonarr*linux*.tar.gz
mv Sonarr /usr/local/modules/sonarr
