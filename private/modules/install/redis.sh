#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install redis-server
redis-cli ping
