#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset timeful##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
DBPASSMO=$(pwgen -s 16 1)
D=/disk/admin/modules/timeful

systemctl stop timeful.service
# The database name is fixed in server/db/init.go
MONGODB_PASSWORD=$(jq -r ".password" /disk/admin/modules/_config_/mongodb.json)
mongosh --quiet --host 127.0.0.1 -u admin --authenticationDatabase admin --password="$MONGODB_PASSWORD" << EOF
use schej-it
db.dropDatabase()
try { db.dropUser("timefulUser") } catch (e) {}
db.createUser({ user: "timefulUser", pwd: "${DBPASSMO}", roles: [ { role: "readWrite", db: "schej-it" } ] })
EOF

rm -rf $D
mkdir -p $D
# server/.env (godotenv, read from the working directory). Without Google/Microsoft client ids, events are made without signing in
cat > $D/.env << EOF
MONGODB_URI=mongodb://timefulUser:${DBPASSMO}@127.0.0.1:27017/schej-it
ENCRYPTION_KEY=$(head -c 32 /dev/urandom | base64)
SESSION_SECRET=$(head -c 32 /dev/urandom | base64)
CORS_ORIGINS=https://timeful.${PRIMARY}
TRUSTED_PROXIES=127.0.0.1
EOF
chmod 600 $D/.env
chown -R admin:admin $D
systemctl start timeful.service
systemctl enable timeful.service

echo "{\"email\":\"admin@${PRIMARY}\", \"dbname\":\"schej-it\", \"dbuser\":\"timefulUser\", \"dbpass\":\"${DBPASSMO}\"}" > /disk/admin/modules/_config_/timeful.json
chown admin:admin /disk/admin/modules/_config_/timeful.json

# Automatic login of the admin: the sign-in is Google or an emailed code (sent through listmonk, not set up). /_tflogin.php
# (the homepage, Apache config of the json) stores a code as the email sign-in does (otpCodes, 10 min, no email) and verifies
# it when mod_app has set Remote-User (the admin only): its first verification creates the account. The session cookie
# goes to the browser
cat > $D/tflogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/timeful.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["email"]) || empty($config["dbpass"])) {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated Timeful gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it answers (401 when signed out)
$ch = curl_init("http://127.0.0.1:8183/api/auth/status");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (in_array(curl_getinfo($ch, CURLINFO_RESPONSE_CODE), [0, 502, 503])) {
	$_GET["m"] = "timeful";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$email = strtolower(trim($config["email"]));
$code = sprintf("%06d", random_int(0, 999999));
try {
	$manager = new MongoDB\Driver\Manager("mongodb://127.0.0.1:27017/schej-it?directConnection=true", ["username" => $config["dbuser"], "password" => $config["dbpass"], "authSource" => "schej-it"]);
	$bulk = new MongoDB\Driver\BulkWrite();
	$bulk->delete(["email" => $email]);
	$bulk->insert(["email" => $email, "code" => $code, "expiresAt" => new MongoDB\BSON\UTCDateTime((time() + 600) * 1000), "attempts" => 0]);
	$manager->executeBulkWrite("schej-it.otpCodes", $bulk);
} catch (Exception $e) {
	header("Location: /");
	exit;
}
$ch = curl_init("http://127.0.0.1:8183/api/auth/otp/verify");
curl_setopt_array($ch, [
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_HEADER => true,
	CURLOPT_POST => true,
	CURLOPT_POSTFIELDS => json_encode(["email" => $email, "code" => $code, "timezoneOffset" => 0, "firstName" => "Admin", "lastName" => ""]),
	CURLOPT_HTTPHEADER => ["Host: " . $_SERVER["HTTP_HOST"], "Content-Type: application/json", "X-Forwarded-Proto: https"],
	CURLOPT_TIMEOUT => 20,
]);
$response = curl_exec($ch);
foreach (explode("\r\n", substr($response, 0, curl_getinfo($ch, CURLINFO_HEADER_SIZE))) as $line)
	if (stripos($line, "Set-Cookie:") === 0)
		header($line, false);
header("Location: /");
PHPEOF
chown root:root $D/tflogin.php
chmod 644 $D/tflogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
