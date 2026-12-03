#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# khoj requires python < 3.13
apt-get -y install libpq-dev
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -v 3.12 -s
# starlette 1.x dropped TemplateResponse(name, context) that khoj uses: the fastapi/starlette of its release
$DIR/bin/pip install khoj==$VERSION "fastapi==0.115.14" "starlette<0.47"
# collectstatic of the start writes into the package
rm -rf $DIR/lib/python3.12/site-packages/khoj/static
ln -sfn /disk/admin/modules/khoj/static $DIR/lib/python3.12/site-packages/khoj/static
