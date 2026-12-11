#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Static site, no build: the archive of the version (commit, branch or HEAD) of the repository
GITHUB=$(jq -r .github "$(dirname "$0")/../$MODULE.json")
FILE=$MODULE-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/$GITHUB/archive/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
sed -i -e 's/google.com/maxi.cloud/' $DIR/index.html
