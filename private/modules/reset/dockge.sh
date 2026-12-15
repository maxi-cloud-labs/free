#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset dockge##################"
systemctl stop dockge.service
rm -rf /disk/admin/modules/dockge
mkdir -p /disk/admin/modules/dockge/data /disk/admin/modules/dockge/stacks
chown -R admin:admin /disk/admin/modules/dockge
systemctl start dockge.service
systemctl enable dockge.service

# The admin account (the setup page of a first visit) over its socket.io, then its login token: no expiry, valid until the
# password changes. Kept for the automatic login (/_dklogin.php, the homepage, Apache config of the json)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s 16 1)
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8153/ && break
	sleep 1
done
cd /usr/local/modules/dockge
for I in $(seq 10); do
	TOKEN=$(U="${CLOUDNAME}" P="${PASSWD}" timeout 20 node -e '
const s = require("socket.io-client").io("http://127.0.0.1:8153", { transports: ["websocket"] });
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
[ -n "$TOKEN" ] || echo "dockge: admin setup failed"
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"token\":\"${TOKEN}\"}" > /disk/admin/modules/_config_/dockge.json
chown admin:admin /disk/admin/modules/_config_/dockge.json
# The page stores the token as the web app does (localStorage, remember) when mod_app has set Remote-User (the admin only)
cat > /disk/admin/modules/dockge/dklogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/dockge.json"), true);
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
chown root:root /disk/admin/modules/dockge/dklogin.php
chmod 644 /disk/admin/modules/dockge/dklogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
