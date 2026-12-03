#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Library of the hardware app (app/Makefile): built in /home/ai/build/lvgl with the configuration of the app
FILE=lvgl-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/lvgl/lvgl/archive/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/lvgl
mkdir /home/ai/build/lvgl
tar -xzf $FILE -C /home/ai/build/lvgl --strip-components=1
cd /home/ai/build/lvgl
ln -sf ../../app/lv_conf.h
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j$(nproc)
