#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install binaryen
cd /home/ai/build
mkdir binaryen
cd binaryen
wget -nv https://raw.githubusercontent.com/extism/js-pdk/main/install.sh
bash install.sh
