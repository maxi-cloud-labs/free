#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install imagemagick fonts-liberation gnupg libmagic-dev libzbar0t64 poppler-utils unpaper ghostscript icc-profiles-free qpdf libleptonica6 pngquant tesseract-ocr tesseract-ocr-eng
FILE=paperless-ngx-${VERSION}.tar.xz
cd /home/ai/build
WGET https://github.com/paperless-ngx/paperless-ngx/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xJf $FILE -C $DIR --strip-components=1
rm -rf $DIR/docker $DIR/docs
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR/venv -s
$DIR/venv/bin/pip install -r $DIR/requirements.txt
