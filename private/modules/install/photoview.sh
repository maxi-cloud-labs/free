#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libdlib-dev libblas-dev libopenblas-dev liblapack-dev libjpeg-dev libheif-dev libimage-exiftool-perl ffmpeg
FILE=photoview-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/photoview/photoview/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/photoview $DIR
mkdir /home/ai/build/photoview $DIR
tar -xzf $FILE -C /home/ai/build/photoview --strip-components=1
cd /home/ai/build/photoview/ui
npm ci --ignore-scripts
npm run build -- --base=/
cd ../api
# The libheif binding of go.mod doesn't build with the libheif 1.23 headers of trixie
go get github.com/strukturag/libheif@v1.23.6
# go-face links -lcblas: Debian has no libcblas.so, the cblas of openblas is used (the binary then needs libopenblas.so.0)
mkdir -p /home/ai/build/cblas
ln -sf /usr/lib/aarch64-linux-gnu/libopenblas.so /home/ai/build/cblas/libcblas.so
CGO_LDFLAGS="-L/home/ai/build/cblas" CGO_ENABLED=1 go build -o photoview .
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	cp photoview $DIR/
	cp -a data $DIR/
	cp -a ../ui/dist $DIR/ui
	cd /home/ai/build
	rm -rf /home/ai/build/photoview
fi
