#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install sshpass
mkdir -p $DIR
cd $DIR
npm init -y
npm install wetty@${VERSION#v}
