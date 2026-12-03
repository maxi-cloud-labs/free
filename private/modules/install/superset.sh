#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libpq-dev libsasl2-dev libldap2-dev
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s -v 3.11
# The versions tested upstream (requirements/base.txt as constraints): newer ones break it (flask-caching 2.5, flask-limiter without rich...)
cd /home/ai/build
WGET https://raw.githubusercontent.com/apache/superset/${VERSION}/requirements/base.txt superset-${VERSION}-base.txt
grep -E "^[A-Za-z0-9._-]+==" /home/ai/build/superset-${VERSION}-base.txt > /home/ai/build/superset-constraints.txt
# PyPI only: piwheels lists wheels whose metadata it doesn't serve (404 on cattrs)
PIP_CONFIG_FILE=/dev/null $DIR/bin/pip install -c /home/ai/build/superset-constraints.txt apache-superset==$VERSION gunicorn rich cachetools || exit 1
$DIR/bin/superset --help > /dev/null || exit 1
