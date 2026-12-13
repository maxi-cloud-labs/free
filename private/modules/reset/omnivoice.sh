#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset omnivoice##################"
systemctl stop omnivoice.service
rm -rf /disk/admin/modules/omnivoice
mkdir /disk/admin/modules/omnivoice
# The model (2.4 GB, downloaded by the first start otherwise: a stop in the middle, idle suspend, leaves it incomplete)
HF_HOME=/disk/admin/modules/omnivoice/hf /usr/local/modules/omnivoice/bin/hf download k2-fsa/OmniVoice > /dev/null 2>&1 || echo "omnivoice: model download failed"

systemctl start omnivoice.service
systemctl enable omnivoice.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
