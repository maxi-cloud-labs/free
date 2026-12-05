#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=it-tools-${VERSION#v}.zip
cd /home/ai/build
WGET https://github.com/CorentinTh/it-tools/releases/download/${VERSION}/$FILE
rm -rf $DIR /tmp/ittools
unzip -o -q -d /tmp/ittools $FILE
mv /tmp/ittools/dist $DIR
rm -rf /tmp/ittools
