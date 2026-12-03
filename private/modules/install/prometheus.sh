#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install prometheus
systemctl disable prometheus
