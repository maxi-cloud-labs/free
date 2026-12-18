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
# The page answers before the socket accepts the setup: retried. Then its login token (no expiry, valid until the password
# changes), kept for the automatic login (/_uklogin.php, the homepage, Apache config of the json), as dockge
for I in $(seq 10); do
	TOKEN=$(U="${CLOUDNAME}" P="${PASSWD}" timeout 20 node -e '
const s = require("socket.io-client").io("http://127.0.0.1:8138", { transports: ["websocket"] });
const login = () => s.emit("login", { username: process.env.U, password: process.env.P, token: "" }, (r) => {
	console.log(r && r.ok ? r.token : "");
	process.exit(0);
});
s.on("connect", () => s.emit("setup", process.env.U, process.env.P, () => login()));
s.on("connect_error", () => process.exit(1));
')
	[ -n "$TOKEN" ] && break
	sleep 3
done
[ -n "$TOKEN" ] || echo "uptimekuma: admin setup failed"
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"token\":\"${TOKEN}\"}" > /disk/admin/modules/_config_/uptimekuma.json
chown admin:admin /disk/admin/modules/_config_/uptimekuma.json
# The page stores the token as the web app does (localStorage, remember) when mod_app has set Remote-User (the admin only)
cat > /disk/admin/modules/uptimekuma/uklogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/uptimekuma.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["token"])) {
	header("Location: /");
	exit;
}
?>
<!doctype html>
<script>
localStorage.setItem("remember", "1");
localStorage.setItem("token", <?=json_encode($config["token"]);?>);
location.replace("/");
</script>
PHPEOF
chown root:root /disk/admin/modules/uptimekuma/uklogin.php
chmod 644 /disk/admin/modules/uptimekuma/uklogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
