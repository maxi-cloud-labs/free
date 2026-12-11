#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get install -y libleptonica-dev zlib1g-dev libreoffice-writer libreoffice-calc libreoffice-impress unpaper ocrmypdf
apt-get install -y tesseract-ocr
# Stirling-PDF 2.x is built for java 25 (the java module stays on 21)
apt-get install -y openjdk-25-jre-headless
# The jar of the release and the scripts of the repository
rm -rf $DIR
mkdir -p $DIR
cp -a /home/ai/build/cache/clone/stirlingpdf/scripts $DIR/
cd $DIR
# The service disables the LibreOffice and OCR groups, so no python venv is needed
WGET https://github.com/Stirling-Tools/Stirling-PDF/releases/download/${VERSION}/Stirling-PDF.jar
# WGET links into the download cache, which is not in the image: the jar is kept as a copy
cp --remove-destination "$(readlink Stirling-PDF.jar)" Stirling-PDF.jar || exit 1
