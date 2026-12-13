#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install prometheus
systemctl disable prometheus
# Pulled by ipmitool (node-exporter collectors): no IPMI on a Pi, its init script fails at every boot
systemctl disable openipmi
