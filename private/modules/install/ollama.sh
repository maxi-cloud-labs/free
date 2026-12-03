#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv -O ollama.sh https://ollama.com/install.sh
sh ollama.sh > /dev/null
mkdir /usr/local/modules/ollama
mv /usr/local/bin/ollama  /usr/local/modules/ollama
mv /usr/local/lib/ollama /usr/local/modules/ollama/lib
mv /usr/share/ollama /usr/local/modules/ollama/share
