#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cat $PP/preseed_rally.cfg | debconf-set-selections
apt-get -y install rally
