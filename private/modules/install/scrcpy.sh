#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libavformat-dev libavcodec-dev libavutil-dev libswresample-dev libavdevice-dev libusb-1.0-0-dev libsdl3-dev
apt-get -y install adb
cd /home/ai/build/cache/clone/scrcpy
# The Android server is the prebuilt one of the release (no Android SDK to build it)
WGET https://github.com/Genymobile/scrcpy/releases/download/${VERSION}/scrcpy-server-${VERSION}
rm -rf build
meson setup build --buildtype=release -Dprebuilt_server=$PWD/scrcpy-server-${VERSION}
meson compile -C build
meson install -C build
