#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=CyberChef_${VERSION}.zip
cd /home/ai/build
WGET https://github.com/gchq/CyberChef/releases/download/${VERSION}/$FILE
rm -rf $DIR
unzip -o -q -d $DIR $FILE
ln -sf CyberChef_${VERSION}.html $DIR/index.html
