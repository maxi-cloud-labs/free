#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset uptimekuma##################"
systemctl stop uptimekuma.service
rm -rf /disk/admin/modules/uptimekuma
mkdir -p /disk/admin/modules/uptimekuma
# SQLite without the database page of the first start (Uptime Kuma 2)
echo '{"type":"sqlite"}' > /disk/admin/modules/uptimekuma/db-config.json
chown -R admin:admin /disk/admin/modules/uptimekuma
systemctl start uptimekuma.service
systemctl enable uptimekuma.service

# The admin (the setup page) through the "setup" event of its socket.io, with the client of the module
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s 16 1)
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8138/ && break
	sleep 2
done
cd /usr/local/modules/uptimekuma
# The page answers before the socket accepts the setup: retried
for I in $(seq 10); do
	R=$(U="${CLOUDNAME}" P="${PASSWD}" timeout 20 node -e '
const s = require("socket.io-client").io("http://127.0.0.1:8138", { transports: ["websocket"] });
s.on("connect", () => s.emit("setup", process.env.U, process.env.P, (r) => { console.log(r && r.ok ? "ok" : JSON.stringify(r)); process.exit(0); }));
s.on("connect_error", (e) => { console.log(e.message); process.exit(1); });
')
	[ "$R" = "ok" ] && break
	sleep 3
done
[ "$R" = "ok" ] || echo "uptimekuma: admin setup failed: $R"
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/uptimekuma.json
chown admin:admin /disk/admin/modules/_config_/uptimekuma.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
