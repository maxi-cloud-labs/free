#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/beautifierweb
make js
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude node_modules ./ $DIR/
