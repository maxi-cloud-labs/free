#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset iopaint##################"
systemctl stop iopaint.service
# The lama model is downloaded into models/ at the first start
rm -rf /disk/admin/modules/iopaint
mkdir -p /disk/admin/modules/iopaint/models /disk/admin/modules/iopaint/output
chown -R admin:admin /disk/admin/modules/iopaint
systemctl start iopaint.service
systemctl enable iopaint.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
