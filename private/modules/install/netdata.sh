#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# netdata-repo adds the apt source and key of Netdata
FILE=netdata-repo_5-6+debian13_all.deb
cd /home/ai/build
WGET https://repository.netdata.cloud/repos/repoconfig/debian/trixie/$FILE
apt-get -y install ./$FILE
apt-get update
apt-get -y install netdata
systemctl disable --now netdata.service
# Only reachable through Apache2, no telemetry
if grep -q "^\[web\]" /etc/netdata/netdata.conf; then
	sed -i -e 's|^\[web\]|[web]\n    bind to = 127.0.0.1:19999|' /etc/netdata/netdata.conf
else
	printf "[web]\n    bind to = 127.0.0.1:19999\n" >> /etc/netdata/netdata.conf
fi
touch /etc/netdata/.opt-out-from-anonymous-statistics
