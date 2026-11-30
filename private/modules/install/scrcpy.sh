#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install libavformat-dev libavcodec-dev libavutil-dev libswresample-dev libavdevice-dev libusb-1.0-0-dev libsdl2-dev
apt-get -y install adb
cd /usr/local/modules/scrcpy
rm -rf build
meson setup build
meson compile -C build
 wget -nv --show-progress --progress=bar:force:noscroll -O build/server/scrcpy-server https://github.com/Genymobile/scrcpy/releases/download/v3.3.4/scrcpy-server-v3.3.4
meson install -C build
