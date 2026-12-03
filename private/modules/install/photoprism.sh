#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libimage-exiftool-perl ffmpeg libvips42t64 libheif-examples
FILE=photoprism_${VERSION}-linux-arm64.tar.gz
cd /home/ai/build
WGET https://github.com/photoprism/photoprism/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR
