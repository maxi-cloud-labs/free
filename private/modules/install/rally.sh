#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cat $PP/preseed_rally.cfg | debconf-set-selections
# dbconfig falls back to mysql (and asks its password) when the preseeded sqlite3 support is not installed
apt-get -y install dbconfig-sqlite3 sqlite3
apt-get -y install rally
