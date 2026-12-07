#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f /usr/local/modules/openwebui -v 3.11 -s
echo "PATH before any modif: $PATH"
PATHOLD=$PATH
PATH=/usr/local/modules/openwebui/bin:$PATHOLD
export PATH=/usr/local/modules/openwebui/bin:$PATHOLD
echo "PATH new: $PATH python: `python --version`"
# PyPI only (not the piwheels of /etc/pip.conf), the CPU torch first: from PyPI, torch on aarch64 pulls the CUDA wheels
# (gigabytes, "No space left on device"); downloads in the build folder, not the tmpfs /tmp
mkdir -p /home/ai/build/tmp
export PIP_CONFIG_FILE=/dev/null TMPDIR=/home/ai/build/tmp
pip install torch --index-url https://download.pytorch.org/whl/cpu || exit 1
pip install open-webui || exit 1
unset PIP_CONFIG_FILE TMPDIR
PATH=$PATHOLD
export PATH=$PATHOLD
echo "PATH restored: $PATH"
#ln -sf /disk/admin/modules/openwebui/data /usr/local/modules/openwebui/lib/python3.11/site-packages/open_webui/
