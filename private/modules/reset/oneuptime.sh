#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset oneuptime##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)A1
DBPASS=$(pwgen -s 16 1)
CHPASSO=$(pwgen -s 16 1)
CHPASS=$(jq -r ".password" /disk/admin/modules/_config_/clickhouse.json)
D=/disk/admin/modules/oneuptime
L=/usr/local/modules/oneuptime

systemctl stop oneuptime.service
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS oneuptimedb;
DROP USER IF EXISTS oneuptimeuser;
CREATE USER oneuptimeuser WITH ENCRYPTED PASSWORD '${DBPASS}';
CREATE DATABASE oneuptimedb OWNER oneuptimeuser;
\q
EOF
unset PGPASSWORD
redis-cli -n 11 flushdb > /dev/null

# The analytics schema is always ON CLUSTER 'oneuptime' (Distributed over ReplicatedMergeTree): the one-node cluster and embedded
# Keeper of Clickhouse/config.d/cluster.xml, on the ports and paths of the clickhouse module, the replica reached as oneuptime
cat > /etc/clickhouse-server/config.d/oneuptime.xml << EOF
<clickhouse>
	<keeper_server>
		<tcp_port>9181</tcp_port>
		<server_id>1</server_id>
		<log_storage_path>/disk/admin/modules/clickhouse/coordination/log</log_storage_path>
		<snapshot_storage_path>/disk/admin/modules/clickhouse/coordination/snapshots</snapshot_storage_path>
		<coordination_settings>
			<operation_timeout_ms>10000</operation_timeout_ms>
			<session_timeout_ms>30000</session_timeout_ms>
			<raft_logs_level>warning</raft_logs_level>
		</coordination_settings>
		<raft_configuration>
			<server>
				<id>1</id>
				<hostname>127.0.0.1</hostname>
				<port>9234</port>
			</server>
		</raft_configuration>
	</keeper_server>
	<zookeeper>
		<node>
			<host>127.0.0.1</host>
			<port>9181</port>
		</node>
	</zookeeper>
	<!-- The free entries thresholds of the small pool of the clickhouse module (its merge_tree section), for the replicated tables -->
	<!-- Replication needs the interserver port (removed by the clickhouse module): loopback only (listen_host) -->
	<interserver_http_port>8223</interserver_http_port>
	<interserver_http_host>127.0.0.1</interserver_http_host>
	<!-- The ON CLUSTER creation of the replicated tables checks the defaults (20, 25) against pool size (4) * this ratio -->
	<background_merges_mutations_concurrency_ratio>7</background_merges_mutations_concurrency_ratio>
	<replicated_merge_tree>
		<number_of_free_entries_in_pool_to_execute_mutation>2</number_of_free_entries_in_pool_to_execute_mutation>
		<number_of_free_entries_in_pool_to_lower_max_size_of_merge>2</number_of_free_entries_in_pool_to_lower_max_size_of_merge>
		<number_of_free_entries_in_pool_to_execute_optimize_entire_partition>2</number_of_free_entries_in_pool_to_execute_optimize_entire_partition>
	</replicated_merge_tree>
	<macros>
		<shard>01</shard>
		<replica>replica-1</replica>
		<cluster>oneuptime</cluster>
	</macros>
	<remote_servers>
		<oneuptime>
			<shard>
				<internal_replication>true</internal_replication>
				<replica>
					<host>127.0.0.1</host>
					<port>8195</port>
					<user>oneuptimeuser</user>
					<password>${CHPASSO}</password>
				</replica>
			</shard>
		</oneuptime>
	</remote_servers>
</clickhouse>
EOF
chown clickhouse:clickhouse /etc/clickhouse-server/config.d/oneuptime.xml
chmod 640 /etc/clickhouse-server/config.d/oneuptime.xml
systemctl restart clickhouse.service
for I in $(seq 60); do
	clickhouse-client --port 8195 --password "$CHPASS" -q "SELECT count() FROM system.clusters WHERE cluster = 'oneuptime'" 2> /dev/null | grep -q 1 && break
	sleep 1
done
clickhouse-client --port 8195 --password "$CHPASS" -n << EOF
DROP DATABASE IF EXISTS oneuptimedb ON CLUSTER oneuptime SYNC;
DROP USER IF EXISTS oneuptimeuser;
CREATE USER oneuptimeuser IDENTIFIED WITH sha256_password BY '${CHPASSO}' HOST IP '127.0.0.1';
CREATE DATABASE oneuptimedb ON CLUSTER oneuptime;
GRANT ALL ON oneuptimedb.* TO oneuptimeuser;
GRANT CLUSTER ON *.* TO oneuptimeuser;
GRANT TABLE ENGINE ON * TO oneuptimeuser;
GRANT REMOTE ON *.* TO oneuptimeuser;
GRANT SYSTEM ON *.* TO oneuptimeuser;
GRANT CREATE TEMPORARY TABLE ON *.* TO oneuptimeuser;
GRANT dictGet ON *.* TO oneuptimeuser;
GRANT SELECT ON system.* TO oneuptimeuser;
GRANT SHOW ON *.* TO oneuptimeuser;
EOF

rm -rf $D
mkdir -p $D
# The frontends answer only on HOST (primaryHostOnly of FeatureSet/Frontend)
cat > $D/env << EOF
HOST=oneuptime.${PRIMARY}
HTTP_PROTOCOL=https
ONEUPTIME_SECRET=$(openssl rand -hex 32)
ENCRYPTION_SECRET=$(openssl rand -hex 32)
IS_ENTERPRISE_EDITION=false
DATABASE_HOST=127.0.0.1
DATABASE_PORT=5432
DATABASE_NAME=oneuptimedb
DATABASE_USERNAME=oneuptimeuser
DATABASE_PASSWORD=${DBPASS}
REDIS_HOST=127.0.0.1
REDIS_PORT=6379
REDIS_DB=11
REDIS_PASSWORD=
CLICKHOUSE_HOST=127.0.0.1
CLICKHOUSE_PORT=8194
CLICKHOUSE_USER=oneuptimeuser
CLICKHOUSE_PASSWORD=${CHPASSO}
CLICKHOUSE_DATABASE=oneuptimedb
CLICKHOUSE_CLUSTER_NAME=oneuptime
DISABLE_TELEMETRY=true
LOG_LEVEL=WARN
EOF
chmod 600 $D/env
chown -R admin:admin $D

su -s /bin/sh admin -c "set -a; . $D/env; set +a; export NODE_ENV=production PRODUCTION=true; cd /usr/src/app; node --no-node-snapshot --require ../Common/Server/Utils/TsNode/PrecompiledSourceMaps.js Migrate.js" > $D/migrate.log 2>&1 || echo "oneuptime: migrations failed, see $D/migrate.log"
systemctl reset-failed oneuptime.service 2> /dev/null
systemctl start oneuptime.service
systemctl enable oneuptime.service

# The first account (registration of a self-hosted server without account: Identity/Utils/FirstAccount.ts) is the admin
for I in $(seq 90); do
	curl -sf -o /dev/null http://127.0.0.1:8220/status/ready && break
	sleep 2
done
curl -s -o $D/register.log -w "%{http_code}" -X POST -H "Content-Type: application/json" -H "Host: oneuptime.${PRIMARY}" \
	-d "{\"data\":{\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\",\"name\":\"Admin\",\"companyName\":\"${CLOUDNAME}\",\"companyPhoneNumber\":\"+10000000000\"}}" \
	http://127.0.0.1:8220/api/identity/signup | grep -q "^20" || echo "oneuptime: signup failed, see $D/register.log"
# No other sign-up (the admin invites the users)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql -q -d oneuptimedb" << EOF
UPDATE "GlobalConfig" SET "disableSignup" = true;
EOF
unset PGPASSWORD

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"oneuptimedb\", \"dbuser\":\"oneuptimeuser\", \"dbpass\":\"${DBPASS}\", \"clickhousepass\":\"${CHPASSO}\"}" > /disk/admin/modules/_config_/oneuptime.json
chown admin:admin /disk/admin/modules/_config_/oneuptime.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
