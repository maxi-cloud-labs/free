#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install fscrypt libpam-fscrypt
