#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir -p $DIR
cd $DIR
npm init -y
npm install psitransfer@${VERSION#v}
