#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Static site, no build
FILE=markdown-editor-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/jbt/markdown-editor/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
