#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=stremio-web-${VERSION}.zip
cd /home/ai/build
WGET https://github.com/Stremio/stremio-web/releases/download/${VERSION}/stremio-web.zip $FILE
rm -rf $DIR /tmp/stremio
unzip -o -q -d /tmp/stremio $FILE
mv /tmp/stremio/build $DIR
rm -rf /tmp/stremio
