#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset minios3##################"
# The S3 API has no page (its health URLs answer an empty body, the rest XML errors): /_status.php (the homepage, Apache) tells
# whether it is ready, in JSON
mkdir -p /disk/admin/modules/minios3
cat > /disk/admin/modules/minios3/status.php << 'EOF'
<?php
header("Content-Type: application/json");
header("Cache-Control: no-store");
$ch = curl_init("http://127.0.0.1:9000/minio/health/ready");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
$ready = curl_getinfo($ch, CURLINFO_RESPONSE_CODE) == 200;
http_response_code($ready ? 200 : 503);
echo json_encode(["service" => "MinIO S3 API", "endpoint" => "https://" . $_SERVER["HTTP_HOST"], "status" => $ready ? "ok" : "unavailable"], JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT), "\n";
EOF
echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
