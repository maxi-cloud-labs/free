#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv -O ollama.sh https://ollama.com/install.sh
sh ollama.sh > /dev/null
# Same layout as upstream (bin/ollama, lib/ollama/): ollama looks for llama-server in ../lib/ollama of its binary
mkdir -p /usr/local/modules/ollama/bin /usr/local/modules/ollama/lib
mv /usr/local/bin/ollama /usr/local/modules/ollama/bin
mv /usr/local/lib/ollama /usr/local/modules/ollama/lib
mv /usr/share/ollama /usr/local/modules/ollama/share
# The upstream installer creates and enables ollama.service: ollama runs in its container (container.sh), not natively
systemctl disable ollama.service
rm -f /etc/systemd/system/ollama.service
systemctl daemon-reload
