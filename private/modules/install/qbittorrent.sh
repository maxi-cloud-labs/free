#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://launchpad.net/~qbittorrent-team/+archive/ubuntu/qbittorrent-stable/+files/qbittorrent-nox_5.1.4.99~202511192332-8742-33e5e7722~ubuntu25.04.1_arm64.deb
wget -nv https://launchpad.net/~qbittorrent-team/+archive/ubuntu/qbittorrent-stable/+files/libtorrent-rasterbar2.0_2.0.11.git20251111.195f94d4a1-1ppa1~25.04_arm64.deb
apt-get -y install libqt6sql6 libqt6sql6-sqlite libqt6xml6 libqt6network6
dpkg -i qbittorrent* libtorrent-rasterbar*
