#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset radicale##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/radicale
PORT=8231

systemctl stop radicale.service
rm -rf $D
mkdir -p $D/collections
cat > $D/config << EOF2
[server]
hosts = 127.0.0.1:${PORT}

[auth]
type = htpasswd
htpasswd_filename = ${D}/users
htpasswd_encryption = bcrypt

[rights]
type = owner_only

[storage]
filesystem_folder = ${D}/collections
EOF2
htpasswd -B -b -c $D/users "${CLOUDNAME}" "${PASSWD}" 2> /dev/null
chmod 600 $D/users
chown -R admin:admin $D
systemctl start radicale.service
systemctl enable radicale.service

for I in $(seq 30); do
	curl -s -m 2 -o /dev/null http://127.0.0.1:${PORT}/ && break
	sleep 1
done
# A first calendar, so AgenDAV (and any client) opens on one
curl -s -o /dev/null -w "radicale: calendar %{http_code}\n" -u "${CLOUDNAME}:${PASSWD}" -X MKCOL -H "Content-Type: application/xml" \
	--data '<?xml version="1.0" encoding="UTF-8"?><mkcol xmlns="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav" xmlns:I="http://apple.com/ns/ical/"><set><prop><resourcetype><collection/><C:calendar/></resourcetype><displayname>Calendar</displayname><I:calendar-color>#2196f3</I:calendar-color><C:supported-calendar-component-set><C:comp name="VEVENT"/><C:comp name="VTODO"/></C:supported-calendar-component-set></prop></set></mkcol>' \
	"http://127.0.0.1:${PORT}/${CLOUDNAME}/calendar/"

jq -n --arg u "${CLOUDNAME}" --arg p "${PASSWD}" '{username:$u, password:$p}' > /disk/admin/modules/_config_/radicale.json
chown admin:admin /disk/admin/modules/_config_/radicale.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
