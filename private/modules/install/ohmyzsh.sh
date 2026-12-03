#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install zsh
FILE=ohmyzsh-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/ohmyzsh/ohmyzsh/archive/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
# A user enables it with: cp /usr/local/modules/ohmyzsh/templates/zshrc.zsh-template ~/.zshrc (ZSH=/usr/local/modules/ohmyzsh)
sed -i -e 's|^export ZSH=.*|export ZSH=/usr/local/modules/ohmyzsh|' $DIR/templates/zshrc.zsh-template
