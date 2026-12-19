#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset khoj##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
AITOKEN="khoj.$(pwgen -s 32 1)"

systemctl stop khoj.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS khojdb;
DROP USER IF EXISTS khojuser;
CREATE USER khojuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE khojdb OWNER khojuser;
\c khojdb
CREATE EXTENSION vector;
\q
EOF

rm -rf /disk/admin/modules/khoj
mkdir -p /disk/admin/modules/khoj/static
# The admin user and the chat models (those of the AI proxy of the cloud) are created at the first start
cat > /disk/admin/modules/khoj/env << EOF
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=khojdb
POSTGRES_USER=khojuser
POSTGRES_PASSWORD=${DBPASSP}
KHOJ_DJANGO_SECRET_KEY=${SECRET}
KHOJ_ADMIN_EMAIL=${EMAIL}
KHOJ_ADMIN_PASSWORD=${PASSWD}
KHOJ_DOMAIN=khoj.${CLOUDNAME}.maxi.cloud
KHOJ_TELEMETRY_DISABLE=True
OPENAI_BASE_URL=http://127.0.0.1:8091/ai/v1/
OPENAI_API_KEY=${AITOKEN}
EOF
chmod 600 /disk/admin/modules/khoj/env
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"khojdb\", \"dbuser\":\"khojuser\", \"dbpass\":\"${DBPASSP}\", \"aiToken\":\"${AITOKEN}\"}" > /disk/admin/modules/_config_/khoj.json
chown admin:admin /disk/admin/modules/_config_/khoj.json

# Automatic login of the admin: the web login is Google or an emailed link only. /_khlogin.php (the homepage, Apache config of
# the json) stores a sign-in code as the emailed link would (no email sent, its daily limit of the admin cleared), opens the
# link itself when mod_app has set Remote-User (the admin only) and gives its session cookie to the browser
cat > /disk/admin/modules/khoj/khlogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/khoj.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["email"]) || empty($config["dbpass"])) {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated Khoj gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:8166/api/health");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "khoj";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$code = sprintf("%06d", random_int(0, 999999));
try {
	$db = new PDO("pgsql:host=127.0.0.1;dbname=khojdb", "khojuser", $config["dbpass"], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
	$db->prepare("DELETE FROM database_userrequests WHERE slug = 'magic_link_verification' AND user_id = (SELECT id FROM database_khojuser WHERE email = ?)")->execute([$config["email"]]);
	$db->prepare("UPDATE database_khojuser SET email_verification_code = ?, email_verification_code_expiry = now() + interval '5 minutes' WHERE email = ?")->execute([$code, $config["email"]]);
} catch (Exception $e) {
	header("Location: /");
	exit;
}
$ch = curl_init("http://127.0.0.1:8166/auth/magic?" . http_build_query(["code" => $code, "email" => $config["email"]]));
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
header("Location: /");
PHPEOF
chown root:root /disk/admin/modules/khoj/khlogin.php
chmod 644 /disk/admin/modules/khoj/khlogin.php
chown -R admin:admin /disk/admin/modules/khoj
systemctl start khoj.service
systemctl enable khoj.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
