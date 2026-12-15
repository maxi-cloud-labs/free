#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset outline##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/outline
PORT=8187

systemctl stop outline.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS outlinedb;
DROP USER IF EXISTS outlineuser;
CREATE USER outlineuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE outlinedb OWNER outlineuser;
\c outlinedb
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pg_trgm;
\q
EOF

rm -rf $D
mkdir -p $D/data
# Local file storage, sign-in links by mail through the local postfix (the email plugin: outline has no passwords)
cat > $D/env << EOF
URL=https://outline.${PRIMARY}
PORT=${PORT}
SECRET_KEY=$(openssl rand -hex 32)
UTILS_SECRET=$(openssl rand -hex 32)
DATABASE_URL=postgres://outlineuser:${DBPASSP}@127.0.0.1:5432/outlinedb
PGSSLMODE=disable
REDIS_URL=redis://127.0.0.1:6379/2
FILE_STORAGE=local
FILE_STORAGE_LOCAL_ROOT_DIR=${D}/data
FORCE_HTTPS=false
WEB_CONCURRENCY=1
DEFAULT_LANGUAGE=en_US
SMTP_HOST=127.0.0.1
SMTP_PORT=25
SMTP_SECURE=false
SMTP_FROM_EMAIL=outline@${PRIMARY}
RATE_LIMITER_ENABLED=false
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start outline.service
systemctl enable outline.service

# The first workspace and its admin (installation.create works once, while no team exists); the migrations run at the first start
for I in $(seq 180); do
	[ "$(curl -s -m 5 http://127.0.0.1:${PORT}/_health)" = "OK" ] && break
	sleep 2
done
jq -n --arg t "$CLOUDNAME" --arg e "$EMAIL" '{teamName:$t, userName:"Admin", userEmail:$e}' | \
	curl -s -o /dev/null -w "installation %{http_code}\n" -H "Content-Type: application/json" -d @- http://127.0.0.1:${PORT}/api/installation.create

echo "{\"email\":\"${EMAIL}\", \"dbname\":\"outlinedb\", \"dbuser\":\"outlineuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/outline.json
chown admin:admin /disk/admin/modules/_config_/outline.json

# Automatic login of the admin: the login is an emailed link or code only. /_ollogin.php (the homepage, Apache config of the
# json) stores a 6-digit code in Redis as the email sign-in does (no email sent), opens the code callback itself when mod_app
# has set Remote-User (the admin only) and gives its session cookie to the browser
cat > $D/ollogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/outline.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["email"]) || empty($config["dbpass"])) {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated Outline gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:8187/_health");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "outline";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
// One Redis command (RESP), its one-line answer
function redis($socket, array $args) {
	$command = "*" . count($args) . "\r\n";
	foreach ($args as $arg)
		$command .= "$" . strlen($arg) . "\r\n" . $arg . "\r\n";
	fwrite($socket, $command);
	return fgets($socket);
}
$email = strtolower(trim($config["email"]));
$code = sprintf("%06d", random_int(0, 999999));
try {
	$db = new PDO("pgsql:host=127.0.0.1;dbname=outlinedb", "outlineuser", $config["dbpass"], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
	$q = $db->prepare("SELECT \"teamId\" FROM users WHERE email = ? LIMIT 1");
	$q->execute([$email]);
	$teamId = $q->fetchColumn();
} catch (Exception $e) {
	$teamId = false;
}
// The Redis database of REDIS_URL in the env of the reset (2)
$redis = @fsockopen("127.0.0.1", 6379, $errno, $errstr, 3);
if ($teamId === false || !$redis) {
	header("Location: /");
	exit;
}
redis($redis, ["SELECT", "2"]);
redis($redis, ["DEL", "email_verification_attempts:" . $teamId . ":" . $email]);
redis($redis, ["SET", "email_verification_code:" . $teamId . ":" . $email, $code, "PX", "600000"]);
fclose($redis);
$ch = curl_init("http://127.0.0.1:8187/auth/email.callback?" . http_build_query(["code" => $code, "email" => $email, "follow" => "true"]));
curl_setopt_array($ch, [
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_HEADER => true,
	CURLOPT_HTTPHEADER => ["Host: " . $_SERVER["HTTP_HOST"], "X-Forwarded-Proto: https"],
	CURLOPT_TIMEOUT => 20,
]);
$response = curl_exec($ch);
foreach (explode("\r\n", substr($response, 0, curl_getinfo($ch, CURLINFO_HEADER_SIZE))) as $line)
	if (stripos($line, "Set-Cookie:") === 0)
		header($line, false);
header("Location: /home");
PHPEOF
chown root:root $D/ollogin.php
chmod 644 $D/ollogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
