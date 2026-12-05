#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=filegator_${VERSION}.zip
cd /home/ai/build
WGET https://github.com/filegator/static/raw/master/builds/$FILE
rm -rf $DIR /tmp/filegator
unzip -o -q -d /tmp $FILE
mv /tmp/filegator $DIR
# private/ (users, sessions, logs) and repository/ (the files) live in /disk/admin/modules/filegator
cd $DIR
mv private private.bak
rm -rf repository
ln -sf /disk/admin/modules/filegator/private
ln -sf /disk/admin/modules/filegator/repository
