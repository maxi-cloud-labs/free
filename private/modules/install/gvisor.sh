#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://github.com/gvisor/gvisor/releases/download/release-$VERSION/gvisor-aarch64.tar.bz2
mkdir $DIR
tar -xpf gvisor-aarch64.tar.bz2 -C $DIR

# PID 1 and systemctl of a cloud VM on gVisor (container.sh): systemd cannot run there
wget -nv -O $DIR/systemctl3.py https://raw.githubusercontent.com/gdraheim/docker-systemctl-replacement/master/files/docker/systemctl3.py
chmod 755 $DIR/systemctl3.py
