#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release .deb, not Debian's pandoc: built with the server flag (pandoc-server) for the web page
cd /home/ai/build
WGET https://github.com/jgm/pandoc/releases/download/${VERSION}/pandoc-${VERSION}-1-arm64.deb
dpkg -i pandoc-${VERSION}-1-arm64.deb || exit 1

# The web page: trypandoc (the live demo of pandoc.org/try, MIT). Its conversions go to /cgi-bin/pandoc-server.cgi: pandoc run
# under that name is pandoc-server in CGI mode (ScriptAlias of the json), no service
CLONE jgm/trypandoc 827ae368 || exit 1
T=/home/ai/build/cache/clone/trypandoc
rm -rf $DIR
mkdir -p $DIR/cgi-bin
cp -a $T/index.html $T/trypandoc.js $T/style.css $T/examples $DIR/
sed -i "s/__DATE__/${VERSION}/" $DIR/index.html
ln -sf /usr/bin/pandoc $DIR/cgi-bin/pandoc-server.cgi
