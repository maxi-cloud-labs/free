#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

curl -fsSL https://packages.clickhouse.com/rpm/lts/repodata/repomd.xml.key | gpg --dearmor --yes -o /etc/apt/keyrings/clickhouse.gpg
echo "deb [arch=arm64 signed-by=/etc/apt/keyrings/clickhouse.gpg] https://packages.clickhouse.com/deb lts main" > /etc/apt/sources.list.d/clickhouse.list
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get -y install clickhouse-server clickhouse-client
# Our services/clickhouse.service replaces the one of the package
systemctl disable --now clickhouse-server.service
rm -f /usr/lib/systemd/system/clickhouse-server.service /lib/systemd/system/clickhouse-server.service
rm -f /etc/clickhouse-server/users.d/default-password.xml

# Data and users on /disk (users.xml written by the reset), only 127.0.0.1 on ports free here (8123 is homeassistant, 9000 minio),
# and the low-resources settings of the plausible community edition: no system log tables, small caches
cat > /etc/clickhouse-server/config.d/maxi.xml << EOF
<clickhouse>
	<path>/disk/admin/modules/clickhouse/data/</path>
	<tmp_path>/disk/admin/modules/clickhouse/tmp/</tmp_path>
	<user_files_path>/disk/admin/modules/clickhouse/user_files/</user_files_path>
	<format_schema_path>/disk/admin/modules/clickhouse/format_schemas/</format_schema_path>
	<user_directories replace="replace">
		<users_xml>
			<path>/disk/admin/modules/clickhouse/users.xml</path>
		</users_xml>
		<local_directory>
			<path>/disk/admin/modules/clickhouse/access/</path>
		</local_directory>
	</user_directories>
	<listen_host replace="replace">127.0.0.1</listen_host>
	<http_port>8194</http_port>
	<tcp_port>8195</tcp_port>
	<mysql_port remove="1"/>
	<postgresql_port remove="1"/>
	<interserver_http_port remove="1"/>
	<logger>
		<level>warning</level>
		<console>true</console>
		<log remove="1"/>
		<errorlog remove="1"/>
	</logger>
	<mark_cache_size>268435456</mark_cache_size>
	<index_mark_cache_size>67108864</index_mark_cache_size>
	<uncompressed_cache_size>16777216</uncompressed_cache_size>
	<max_server_memory_usage_to_ram_ratio>0.3</max_server_memory_usage_to_ram_ratio>
	<max_thread_pool_size>256</max_thread_pool_size>
	<background_pool_size>4</background_pool_size>
	<background_schedule_pool_size>4</background_schedule_pool_size>
	<!-- 4 x 7 = 28: an ALTER (plausible's migrations) checks the default per-table free entries (20, 25) against this product,
	not the merge_tree values below. The ratio only lets merges queue on the 4 threads -->
	<background_merges_mutations_concurrency_ratio>7</background_merges_mutations_concurrency_ratio>
	<!-- The free entries thresholds must fit in the small pool (sanity check at start) -->
	<merge_tree>
		<number_of_free_entries_in_pool_to_execute_mutation>2</number_of_free_entries_in_pool_to_execute_mutation>
		<number_of_free_entries_in_pool_to_lower_max_size_of_merge>2</number_of_free_entries_in_pool_to_lower_max_size_of_merge>
		<number_of_free_entries_in_pool_to_execute_optimize_entire_partition>2</number_of_free_entries_in_pool_to_execute_optimize_entire_partition>
	</merge_tree>
	<query_log remove="1"/>
	<query_thread_log remove="1"/>
	<query_views_log remove="1"/>
	<part_log remove="1"/>
	<trace_log remove="1"/>
	<metric_log remove="1"/>
	<asynchronous_metric_log remove="1"/>
	<session_log remove="1"/>
	<text_log remove="1"/>
	<opentelemetry_span_log remove="1"/>
	<processors_profile_log remove="1"/>
	<error_log remove="1"/>
	<latency_log remove="1"/>
	<query_metric_log remove="1"/>
	<blob_storage_log remove="1"/>
	<background_schedule_pool_log remove="1"/>
</clickhouse>
EOF
