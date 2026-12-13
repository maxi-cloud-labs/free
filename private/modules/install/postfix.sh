#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cat $PP/preseed_postfix.cfg | debconf-set-selections
# procmail: mailbox_command of main.cf
apt-get -y install postfix swaks s-nail procmail
