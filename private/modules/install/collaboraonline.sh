#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

curl -fsSL https://www.collaboraoffice.com/downloads/gpg/collaboraonline-release-keyring.gpg -o /etc/apt/keyrings/collaboraonline-release-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/collaboraonline-release-keyring.gpg] https://www.collaboraoffice.com/repos/CollaboraOnline/CODE-deb ./" > /etc/apt/sources.list.d/collaboraonline.list
apt-get update
apt-get -y install coolwsd code-brand
systemctl disable --now coolwsd.service
# TLS is done by Apache2, coolwsd only listens on 127.0.0.1:9980
coolconfig set ssl.enable false
coolconfig set ssl.termination true
coolconfig set net.listen loopback
