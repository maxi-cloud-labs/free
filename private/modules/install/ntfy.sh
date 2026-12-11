#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release binary: the ntfy of Debian has no web app
apt-get -y remove ntfy
FILE=ntfy_${VERSION}_linux_arm64.tar.gz
cd /home/ai/build
WGET https://github.com/binwiederhier/ntfy/releases/download/v${VERSION}/${FILE}
tar -xzf $FILE -C /tmp ntfy_${VERSION}_linux_arm64/ntfy || exit 1
install -m 755 /tmp/ntfy_${VERSION}_linux_arm64/ntfy /usr/local/bin/ntfy
rm -rf /tmp/ntfy_${VERSION}_linux_arm64
