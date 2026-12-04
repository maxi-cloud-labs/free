#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install python3-defusedxml python3-multidict python3-pip python3-requests-toolbelt python3-socks
cd /home/ai/build
WGET https://deb.debian.org/debian/pool/main/h/httpie/httpie_3.2.4-4_all.deb
dpkg -i httpie_3.2.4-4_all.deb
