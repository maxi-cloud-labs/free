#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f /usr/local/modules/litellm -v 3.12 -s
echo "PATH before any modif: $PATH"
PATHOLD=$PATH
PATH=/usr/local/modules/litellm/bin:$PATHOLD
export PATH=/usr/local/modules/litellm/bin:$PATHOLD
echo "PATH new: $PATH python: `python --version`"
cd /usr/local/modules/litellm
# prisma 0.11.0 as the LiteLLM image: prisma.builder (litellm/proxy/db/prisma_engine.py) is prisma._builder since 0.15
pip install litellm 'litellm[proxy]' 'prisma==0.11.0' || exit 1
cd lib/python*/site-packages/litellm/proxy
rm -rf /usr/local/modules/litellm/prismahome
mkdir /usr/local/modules/litellm/prismahome
HOME=/usr/local/modules/litellm/prismahome prisma generate --schema schema.prisma || exit 1
PATH=$PATHOLD
export PATH=$PATHOLD
echo "PATH restored: $PATH"
