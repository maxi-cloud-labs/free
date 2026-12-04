#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://github.com/Lidarr/Lidarr/releases/download/v3.1.6.5079/Lidarr.master.3.1.6.5079.linux-core-arm64.tar.gz
tar -xzf Lidarr.master.3.1.6.5079.linux-core-arm64.tar.gz
mv Lidarr /usr/local/modules/lidarr
