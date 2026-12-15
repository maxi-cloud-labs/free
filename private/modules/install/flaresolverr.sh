#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project, natively: the chromium and chromedriver of Debian, xvfb (headless mode), python 3.11 venv.
# The release binary is x86_64 only
apt-get -y install chromium chromium-driver xvfb
FILE=flaresolverr-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/FlareSolverr/FlareSolverr/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
rm -rf $DIR
mkdir -p $DIR
cp -a /home/ai/build/$MODULE/src/. $DIR/
cp /home/ai/build/$MODULE/requirements.txt /home/ai/build/$MODULE/package.json $DIR/
"$PIPSH" -f $DIR/venv -s -v 3.11
$DIR/venv/bin/pip install -r $DIR/requirements.txt || exit 1
# Its Docker image gives the chromedriver of the distribution as /app/chromedriver, otherwise undetected_chromedriver downloads
# an x86_64 one. It patches the driver in place: a copy writable by admin, made by the reset
sed -i "s|/app/chromedriver|/disk/admin/modules/flaresolverr/chromedriver|g" $DIR/utils.py
grep -q "/disk/admin/modules/flaresolverr/chromedriver" $DIR/utils.py || exit 1
rm -rf /home/ai/build/$MODULE $FILE
