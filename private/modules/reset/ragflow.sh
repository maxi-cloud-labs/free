#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset ragflow##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
S3SECRET=$(pwgen -s 32 1)
AITOKEN="ragflow.$(pwgen -s 32 1)"
BUCKET=ragflow
D=/disk/admin/modules/ragflow
L=/usr/local/modules/ragflow
SERVICES="ragflowes.service ragflownats.service ragflow.service ragflowadmin.service ragflowsyncer.service ragflowingestor.service"

systemctl stop $SERVICES
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS ragflowdb;
DROP USER IF EXISTS 'ragflowuser'@'localhost';
CREATE DATABASE ragflowdb CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'ragflowuser'@'localhost' IDENTIFIED BY '${DBPASS}';
GRANT ALL PRIVILEGES ON ragflowdb.* TO 'ragflowuser'@'localhost';
FLUSH PRIVILEGES;
EOF
redis-cli -n 12 flushdb > /dev/null

# Documents in one bucket of the minio module (MINIO_BUCKET, else a bucket per knowledge base), user limited to it
systemctl start minio.service
rm -rf $D
mkdir -p $D/mc $D/es/data $D/es/logs $D/nats $D/logs
read -r MINIOACCESS MINIOSECRET << EOF
	$(jq -r ".accessKey,.secretKey" /disk/admin/modules/_config_/minio.json | xargs)
EOF
cat > $D/mc/policy.json << EOF
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["s3:*"],"Resource":["arn:aws:s3:::${BUCKET}","arn:aws:s3:::${BUCKET}/*"]}]}
EOF
MC="mc --config-dir $D/mc --quiet"
for I in $(seq 30); do
	$MC alias set local http://127.0.0.1:9000 "$MINIOACCESS" "$MINIOSECRET" > /dev/null 2>&1 && break
	sleep 1
done
$MC rb --force local/$BUCKET > /dev/null 2>&1
$MC mb local/$BUCKET > /dev/null
$MC admin user remove local ragflow > /dev/null 2>&1
$MC admin user add local ragflow "$S3SECRET" > /dev/null
$MC admin policy create local ragflow $D/mc/policy.json > /dev/null
$MC admin policy attach local ragflow --user ragflow > /dev/null
rm -rf $D/mc

# Elasticsearch (docker-compose-base.yml es01): single node, 127.0.0.1, no security; its paths on /disk (jvm.options writes
# gc.log and hs_err relative to the read-only $L/elasticsearch otherwise)
cp -a $L/elasticsearch/config.default $D/es/config
cat >> $D/es/config/elasticsearch.yml << EOF
cluster.name: ragflow
node.name: es01
path.data: ${D}/es/data
path.logs: ${D}/es/logs
network.host: 127.0.0.1
http.port: 9200
discovery.type: single-node
xpack.security.enabled: false
xpack.ml.enabled: false
cluster.routing.allocation.disk.watermark.low: 5gb
cluster.routing.allocation.disk.watermark.high: 3gb
cluster.routing.allocation.disk.watermark.flood_stage: 2gb
EOF
sed -i -e "s|file=logs/gc.log|file=${D}/es/logs/gc.log|" -e "s|-XX:ErrorFile=logs/|-XX:ErrorFile=${D}/es/logs/|" -e "s|-XX:HeapDumpPath=data|-XX:HeapDumpPath=${D}/es/data|" $D/es/config/jvm.options
printf -- "-Xms512m\n-Xmx512m\n" > $D/es/config/jvm.options.d/heap.options

# conf/service_conf.yaml rendered from the template as docker/entrypoint.sh (${VAR:-default}), with these values
export MYSQL_DBNAME=ragflowdb MYSQL_USER=ragflowuser MYSQL_PASSWORD="$DBPASS" MYSQL_HOST=127.0.0.1 MYSQL_PORT=3306
export MINIO_USER=ragflow MINIO_PASSWORD="$S3SECRET" MINIO_HOST=127.0.0.1 MINIO_BUCKET=$BUCKET MINIO_PREFIX_PATH=ragflow
export ES_HOST=127.0.0.1 KVROCKS_HOST=127.0.0.1 KVROCKS_PORT=6379 KVROCKS_PASSWORD= NATS_HOST=127.0.0.1 NATS_PORT=4222
bash -c '
while IFS= read -r line || [ -n "$line" ]; do
	if [[ "$line" =~ \$\{([^:]+):-([^}]*)\} ]]; then
		varname="${BASH_REMATCH[1]}"
		if [ -n "${!varname+x}" ]; then
			eval "echo \"$line\""
		else
			echo "$line" | sed -E "s/\\\$\{[^:]+:-([^}]*)\}/\1/g"
		fi
	else
		eval "echo \"$line\""
	fi
done' < $L/docker/service_conf.yaml.template > $D/service_conf.yaml
# The api and admin servers on 127.0.0.1 only, the kvrocks database of the module
sed -i -e "/^api:/,/^[a-z]/ s|^  host: .*|  host: 127.0.0.1|" -e "/^admin:/,/^[a-z]/ s|^  host: .*|  host: 127.0.0.1|" -e "/^kvrocks:/,/^[a-z]/ s|^  db: .*|  db: 12|" $D/service_conf.yaml
chmod 600 $D/service_conf.yaml
chown -R admin:admin $D

systemctl reset-failed $SERVICES 2> /dev/null
systemctl start ragflowes.service ragflownats.service
for I in $(seq 90); do
	curl -sf -o /dev/null http://127.0.0.1:9200 && break
	sleep 2
done
su -s /bin/sh admin -c "cd $L; bin/ragflow_server --migrate" > $D/logs/migrate.log 2>&1 || echo "ragflow: migrations failed, see $D/logs/migrate.log"
systemctl start $SERVICES
systemctl enable $SERVICES

# The account (sign-up page of a first start); the password travels RSA-encrypted by the public key of conf/public.pem, as
# the web client does. Not superuser: a superuser can only log in to the admin panel (/admin), not to the app
for I in $(seq 60); do
	curl -sf -o /dev/null http://127.0.0.1:9380/api/v1/system/healthz && break
	curl -s http://127.0.0.1:9380/api/v1/system/healthz | grep -q '"db":"ok"' && break
	sleep 2
done
ENC=$(printf "%s" "$(printf "%s" "$PASSWD" | base64 -w 0)" | openssl pkeyutl -encrypt -pubin -inkey $L/conf/public.pem -pkeyopt rsa_padding_mode:pkcs1 | base64 -w 0)
curl -s -o $D/logs/register.log -w "%{http_code}" -X POST -H "Content-Type: application/json" \
	-d "{\"nickname\":\"Admin\",\"email\":\"${EMAIL}\",\"password\":\"${ENC}\"}" http://127.0.0.1:9380/api/v1/users | grep -q "^200" || echo "ragflow: register failed, see $D/logs/register.log"

# The AI proxy of the cloud as the default chat model: provider, its instance, the model (session in the Authorization header)
AUTH=$(curl -s -D - -o /dev/null -X POST -H "Content-Type: application/json" -d "{\"email\":\"${EMAIL}\",\"password\":\"${ENC}\"}" http://127.0.0.1:9380/api/v1/auth/login | grep -i "^authorization:" | cut -d" " -f2- | tr -d "\r")
U=http://127.0.0.1:9380/api/v1
P=OpenAI-API-Compatible
rfapi() {
	curl -s -X "$1" -H "Authorization: $AUTH" -H "Content-Type: application/json" -d "$3" "$U$2" | grep -q '"code":0' || echo "ragflow: AI provider failed at $1 $2"
}
rfapi PUT /providers "{\"provider_name\":\"$P\"}"
rfapi POST /providers/$P/instances "{\"instance_name\":\"mAxI\",\"api_key\":\"${AITOKEN}\",\"base_url\":\"http://127.0.0.1:8091/ai/v1\",\"region\":\"default\"}"
rfapi POST /providers/$P/instances/mAxI/models "{\"model_name\":\"_chat_\",\"model_type\":[\"chat\"],\"max_tokens\":128000}"
rfapi PATCH /models/default "{\"model_name\":\"_chat_\",\"model_instance\":\"mAxI\",\"model_provider\":\"$P\",\"model_type\":\"chat\"}"

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"ragflowdb\", \"dbuser\":\"ragflowuser\", \"dbpass\":\"${DBPASS}\", \"s3user\":\"ragflow\", \"s3secret\":\"${S3SECRET}\", \"aiToken\":\"${AITOKEN}\"}" > /disk/admin/modules/_config_/ragflow.json
chown admin:admin /disk/admin/modules/_config_/ragflow.json

# Automatic login: the app RSA-encrypts the password in the browser (no placeholder for mod_app to swap) and keeps its
# session in localStorage. /_rflogin.php (the homepage, Apache config of the json) logs in through the API when mod_app has
# set Remote-User (the admin only) and answers a page that stores the session as the app does, then opens it
cat > $D/rflogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/ragflow.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["email"]) || empty($config["password"])) {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated RAGFlow gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:9380/api/v1/system/version");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "ragflow";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$encrypted = "";
openssl_public_encrypt(base64_encode($config["password"]), $encrypted, file_get_contents("/usr/local/modules/ragflow/conf/public.pem"), OPENSSL_PKCS1_PADDING);
$ch = curl_init("http://127.0.0.1:9380/api/v1/auth/login");
curl_setopt_array($ch, [
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_HEADER => true,
	CURLOPT_POST => true,
	CURLOPT_POSTFIELDS => json_encode(["email" => $config["email"], "password" => base64_encode($encrypted)]),
	CURLOPT_HTTPHEADER => ["Content-Type: application/json"],
	CURLOPT_TIMEOUT => 20,
]);
$response = curl_exec($ch);
$size = curl_getinfo($ch, CURLINFO_HEADER_SIZE);
$authorization = "";
// The session is the Authorization header of the answer (data.access_token is null with the Go server), plus its cookie
foreach (explode("\r\n", substr($response, 0, $size)) as $line) {
	if (stripos($line, "Authorization:") === 0)
		$authorization = trim(substr($line, 14));
	else if (stripos($line, "Set-Cookie:") === 0)
		header($line, false);
}
$data = json_decode(substr($response, $size), true)["data"] ?? [];
if ($authorization === "") {
	header("Location: /");
	exit;
}
$session = [
	"Authorization" => $authorization,
	"token" => $data["access_token"] ?? "",
	"userInfo" => json_encode(["avatar" => $data["avatar"] ?? null, "name" => $data["nickname"] ?? "", "email" => $data["email"] ?? ""]),
];
?>
<!doctype html>
<script>
const session = <?=json_encode($session);?>;
for (const key in session)
	localStorage.setItem(key, session[key]);
location.replace("/");
</script>
PHPEOF
chown root:root $D/rflogin.php
chmod 644 $D/rflogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
