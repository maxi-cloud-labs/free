#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The servarr update server of Whisparr is gone (404): the stable release of github.com/Whisparr/Whisparr (v3 "eros" is only
# published as develop builds in Whisparr/Whisparr-Eros)
FILE=Whisparr.${VERSION}.linux-arm64.tar.gz
cd /home/ai/build
WGET https://github.com/Whisparr/Whisparr/releases/download/v${VERSION}/$FILE
rm -rf /home/ai/build/Whisparr $DIR
tar -xzf $FILE || exit 1
mv Whisparr $DIR || exit 1
[ -x $DIR/Whisparr ] || exit 1
