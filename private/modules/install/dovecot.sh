#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install dovecot-imapd dovecot-pop3d
