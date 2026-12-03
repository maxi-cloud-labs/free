#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset audiobookshelf##################"
systemctl stop audiobookshelf.service
rm -rf /disk/admin/modules/audiobookshelf
mkdir -p /disk/admin/modules/audiobookshelf/config /disk/admin/modules/audiobookshelf/metadata /disk/admin/modules/audiobookshelf/audiobooks
chown -R admin:admin /disk/admin/modules/audiobookshelf
systemctl start audiobookshelf.service
systemctl enable audiobookshelf.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
