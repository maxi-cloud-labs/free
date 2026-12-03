#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://github.com/silverbulletmd/silverbullet/releases/download/3.0.1/silverbullet-server-linux-aarch64.zip
unzip silverbullet-server-linux-aarch64.zip -d /usr/local/bin
