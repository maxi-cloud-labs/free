#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cat $PP/preseed_postfix.cfg | debconf-set-selections
apt-get -y install postfix swaks s-nail
