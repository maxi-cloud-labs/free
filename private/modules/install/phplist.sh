#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules
 wget -nv --show-progress --progress=bar:force:noscroll https://versaweb.dl.sourceforge.net/project/phplist/phplist/3.6.16/phplist-3.6.16.tgz
tar -xpf phplist-*
rm phplist-*.tgz
mv phplist-* phplist
