#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=AdGuardHome_linux_arm64-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/AdguardTeam/AdGuardHome/releases/download/${VERSION}/AdGuardHome_linux_arm64.tar.gz $FILE
# The archive has ./AdGuardHome/: extracted aside, then its content
rm -rf $DIR AdGuardHome
tar -xzf $FILE
mv AdGuardHome $DIR
