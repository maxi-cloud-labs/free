#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset authentik##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
TOKEN=$(pwgen -s 60 1)
D=/disk/admin/modules/authentik
PORT=8189

systemctl stop authentik.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS authentikdb;
DROP USER IF EXISTS authentikuser;
CREATE USER authentikuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE authentikdb OWNER authentikuser;
\q
EOF

rm -rf $D
mkdir -p $D/data/media $D/certs $D/templates
# The bootstrap variables make the akadmin user at the first start, instead of the initial-setup flow
cat > $D/env << EOF
AUTHENTIK_SECRET_KEY=$(pwgen -s 60 1)
AUTHENTIK_POSTGRESQL__HOST=127.0.0.1
AUTHENTIK_POSTGRESQL__NAME=authentikdb
AUTHENTIK_POSTGRESQL__USER=authentikuser
AUTHENTIK_POSTGRESQL__PASSWORD=${DBPASSP}
AUTHENTIK_LISTEN__HTTP=127.0.0.1:${PORT}
AUTHENTIK_LISTEN__HTTPS=127.0.0.1:8190
AUTHENTIK_LISTEN__METRICS=127.0.0.1:8191
AUTHENTIK_LISTEN__DEBUG=127.0.0.1:8192
AUTHENTIK_LISTEN__DEBUG_PY=127.0.0.1:8193
AUTHENTIK_BLUEPRINTS_DIR=/usr/local/modules/authentik/blueprints
AUTHENTIK_CERT_DISCOVERY_DIR=${D}/certs
AUTHENTIK_STORAGE__FILE__PATH=${D}/data
AUTHENTIK_WEB__WORKERS=1
AUTHENTIK_WORKER__PROCESSES=1
AUTHENTIK_ERROR_REPORTING__ENABLED=false
AUTHENTIK_DISABLE_UPDATE_CHECK=true
AUTHENTIK_DISABLE_STARTUP_ANALYTICS=true
AUTHENTIK_EMAIL__HOST=127.0.0.1
AUTHENTIK_EMAIL__PORT=25
AUTHENTIK_EMAIL__FROM=authentik@${PRIMARY}
AUTHENTIK_EMAIL__TEMPLATE_DIR=${D}/templates
AUTHENTIK_BOOTSTRAP_PASSWORD=${PASSWD}
AUTHENTIK_BOOTSTRAP_EMAIL=${EMAIL}
AUTHENTIK_BOOTSTRAP_TOKEN=${TOKEN}
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start authentik.service
systemctl enable authentik.service
# The first start applies all the migrations and the blueprints (several minutes on a Pi), akadmin exists after that
for I in $(seq 300); do
	[ "$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8189/-/health/ready/)" = "200" ] && break
	sleep 3
done

# The login flow without shadow DOM (compatibility mode: the autologin reaches the fields) and in one step (the password
# on the identification stage), through the API with the bootstrap token
API=http://127.0.0.1:${PORT}/api/v3
for I in $(seq 60); do
	PW=$(curl -s -H "Authorization: Bearer ${TOKEN}" "${API}/stages/password/?name=default-authentication-password" | jq -r ".results[0].pk // empty")
	ID=$(curl -s -H "Authorization: Bearer ${TOKEN}" "${API}/stages/identification/?name=default-authentication-identification" | jq -r ".results[0].pk // empty")
	[ -n "$PW" ] && [ -n "$ID" ] && break
	sleep 5
done
curl -s -o /dev/null -w "%{http_code}" -X PATCH -H "Authorization: Bearer ${TOKEN}" -H "Content-Type: application/json" "${API}/stages/identification/${ID}/" \
	-d "{\"password_stage\":\"${PW}\", \"user_fields\":[\"email\", \"username\"]}" | grep -q "^200" || echo "authentik: identification stage failed"
curl -s -o /dev/null -w "%{http_code}" -X PATCH -H "Authorization: Bearer ${TOKEN}" -H "Content-Type: application/json" "${API}/flows/instances/default-authentication-flow/" \
	-d "{\"compatibility_mode\":true}" | grep -q "^200" || echo "authentik: flow compatibility mode failed"

# Automatic login of the admin: the flow pages are web components (ShadyDOM hides the fields from the page scripts, no form
# autologin). /_aklogin.php (the homepage) runs the authentication flow server-side when mod_app has set Remote-User
# (AppRemoteUser header: the admin only) and gives its session cookie to the browser. The password is in the Apache config
cat > $D/aklogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$password = $_SERVER["AKLOGIN_PASSWORD"] ?? "";
if (empty($_SERVER["HTTP_REMOTE_USER"]) || $password === "") {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated authentik gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:8189/-/health/ready/");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "authentik";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$url ="http://127.0.0.1:8189/api/v3/flows/executor/default-authentication-flow/?query=next%3D%252F";
$ch = curl_init();
curl_setopt_array($ch, [
	CURLOPT_URL => $url,
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_COOKIEFILE => "",
	CURLOPT_HTTPHEADER => ["Host: " . $_SERVER["HTTP_HOST"], "Content-Type: application/json"],
	CURLOPT_TIMEOUT => 20,
]);
curl_exec($ch);
curl_setopt($ch, CURLOPT_POST, true);
curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode(["component" => "ak-stage-identification", "uid_field" => "akadmin", "password" => $password]));
curl_exec($ch);
// The session id changes at login: the last one of the cookie engine
foreach (curl_getinfo($ch, CURLINFO_COOKIELIST) as $line) {
	$f = explode("\t", $line);
	if (count($f) >= 7 && $f[5] === "authentik_session")
		setcookie("authentik_session", $f[6], ["path" => "/", "secure" => true, "httponly" => true, "samesite" => "Lax"]);
}
header("Location: /");
PHPEOF
cat > $D/apache2.conf << APACHEEOF
ProxyPass /_aklogin.php !
Alias /_aklogin.php $D/aklogin.php
<Location /_aklogin.php>
	SetEnv AKLOGIN_PASSWORD ${PASSWD}
</Location>
<Directory $D>
	<Files aklogin.php>
		Require all granted
	</Files>
</Directory>
APACHEEOF
chown root:root $D/aklogin.php $D/apache2.conf
chmod 644 $D/aklogin.php
chmod 600 $D/apache2.conf

echo "{\"username\":\"akadmin\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"authentikdb\", \"dbuser\":\"authentikuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/authentik.json
chown admin:admin /disk/admin/modules/_config_/authentik.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
