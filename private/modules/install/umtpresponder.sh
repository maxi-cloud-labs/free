#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /usr/local/modules/umtpresponder
make
cp umtprd /usr/local/bin
