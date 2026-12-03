#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset clickhouse##################"
PASSWORD=$(pwgen -s 20 1)
HASH=$(printf "%s" "$PASSWORD" | sha256sum | cut -d" " -f1)
D=/disk/admin/modules/clickhouse

systemctl stop clickhouse.service
rm -rf $D
mkdir -p $D/data $D/tmp $D/user_files $D/format_schemas $D/access
# The "default" user, with a password and from 127.0.0.1 only, creates the databases and users of the modules (access_management)
cat > $D/users.xml << EOF
<clickhouse>
	<profiles>
		<default>
			<max_threads>2</max_threads>
		</default>
	</profiles>
	<users>
		<default>
			<password_sha256_hex>${HASH}</password_sha256_hex>
			<networks>
				<ip>127.0.0.1</ip>
				<ip>::1</ip>
			</networks>
			<profile>default</profile>
			<quota>default</quota>
			<access_management>1</access_management>
			<named_collection_control>1</named_collection_control>
		</default>
	</users>
	<quotas>
		<default>
		</default>
	</quotas>
</clickhouse>
EOF
chmod 600 $D/users.xml
chown -R clickhouse:clickhouse $D
systemctl start clickhouse.service
systemctl enable clickhouse.service
for I in $(seq 60); do
	clickhouse-client --port 8195 --password "$PASSWORD" -q "SELECT 1" > /dev/null 2>&1 && break
	sleep 1
done

echo "{\"username\":\"default\", \"password\":\"${PASSWORD}\", \"http\":8194, \"tcp\":8195}" > /disk/admin/modules/_config_/clickhouse.json
chown admin:admin /disk/admin/modules/_config_/clickhouse.json
chmod 600 /disk/admin/modules/_config_/clickhouse.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
