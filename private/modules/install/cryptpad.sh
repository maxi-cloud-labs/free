#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=cryptpad-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/cryptpad/cryptpad/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
npm ci --omit=dev || exit 1
# The client libraries of node_modules copied to www/components
npm run install:components || exit 1
# The OnlyOffice editors (Document, Sheet, Presentation) and the x2t wasm converter of docx/xlsx/pptx, all run in the
# browser. A new instance only needs the newest editor (v9). No rdfind: squashfs already stores duplicates once
bash ./install-office.sh --accept-license --trust-repository --no-rdfind || exit 1
[ -d www/common/onlyoffice/dist/v9 ] && [ -d www/common/onlyoffice/dist/x2t ] || exit 1
# The offline help of the editors (~490 MB, all languages), removed by install-office.sh for v1-v8 only
rm -rf www/common/onlyoffice/dist/v9/web-apps/apps/*/main/resources/help
rm -rf onlyoffice-conf/onlyoffice-builds.git
# customize (the pages built by "npm run build" from the origin, the autologin loader) is written by the reset
rm -rf customize
ln -s /disk/admin/modules/cryptpad/customize customize
