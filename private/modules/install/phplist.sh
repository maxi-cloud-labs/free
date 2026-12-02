#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules
wget -nv -O phplist-3.7.0.tgz https://downloads.sourceforge.net/project/phplist/phplist/3.7.0/phplist-3.7.0.tgz
tar -xpf phplist-*
rm phplist-*.tgz
mv phplist-* phplist
