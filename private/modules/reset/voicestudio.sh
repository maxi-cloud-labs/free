#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset voicestudio##################"
D=/disk/admin/modules/voicestudio

systemctl stop voicestudio.service
rm -rf $D
# data: database, voices, outputs, jobs; hf: the models, downloaded at their first use
mkdir -p $D/data $D/hf
chown -R admin:admin $D
systemctl reset-failed voicestudio.service 2> /dev/null
systemctl start voicestudio.service
systemctl enable voicestudio.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
