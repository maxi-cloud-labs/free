<?php
define('ADMINER_DIR', '/usr/share/adminer');
function adminer_object() {
	foreach (glob(ADMINER_DIR . "/plugins/*.php") as $filename)
		include_once $filename;
	$plugins = array(
		new AdminerVersionNoverify(),
	);
	class Adminer2 extends Adminer\Adminer {
		function loginForm() {
			ob_start();
			parent::loginForm();
			$ret = ob_get_clean();
			$search = "/<select name='auth\\[driver\\]'>.*?<\/select>/s";
			$replace = "<select name='auth[driver]'><option value='sqlite'>SQLite</option></select>";
			$ret = preg_replace($search, $replace, $ret);
			$search = "/<tr><th>Database.*<\/table>/s";
			$replace = "<tr><th>Database<td><select name=\"auth[db]\">";
			$vv = array(
				"/disk/admin/modules/agendav/agendav.sqlite",
				"/disk/admin/modules/audiobookshelf/config/absdatabase.sqlite",
				"/disk/admin/modules/authelia/db.sqlite3",
				"/disk/admin/modules/beszel/data.db",
				"/disk/admin/modules/docuseal/db.sqlite3",
				"/disk/admin/modules/erugo/storage/app/private/database.sqlite",
				"/disk/admin/modules/fail2banui/fail2ban-ui.db",
				"/disk/admin/modules/fireflyiii/storage/database/database.sqlite",
				"/disk/admin/modules/flowise/database.sqlite",
				"/disk/admin/modules/gitea/data/gitea.db",
				"/disk/admin/modules/gotify/data/gotify.db",
				"/disk/admin/modules/homeassistant/home-assistant_v2.db",
				"/disk/admin/modules/langflow/langflow.db",
				"/disk/admin/modules/librephotos/data/db/librephotos.sqlite3",
				"/disk/admin/modules/lidarr/lidarr.db",
				"/disk/admin/modules/n8n/.n8n/database.sqlite",
				"/disk/admin/modules/nocodb/noco.db",
				"/disk/admin/modules/ntfy/user.db",
				"/disk/admin/modules/openclaw/state/openclaw.sqlite",
				"/disk/admin/modules/openwebui/data/webui.db",
				"/disk/admin/modules/palmr/prisma/palmr.db",
				"/disk/admin/modules/pgadmin4/pgadmin4.db",
				"/disk/admin/modules/photoview/photoview.db",
				"/disk/admin/modules/phpbb/phpbb.sqlite3",
				"/disk/admin/modules/pingvinshare/pingvin-share.db",
				"/disk/admin/modules/prowlarr/prowlarr.db",
				"/disk/admin/modules/radarr/radarr.db",
				"/disk/admin/modules/signoz/signoz.db",
				"/disk/admin/modules/sonarr/sonarr.db",
				"/disk/admin/modules/sqliteweb/database.db",
				"/disk/admin/modules/stalwart/data/stalwart.db",
				"/disk/admin/modules/sunrisecms/sunrise.db",
				"/disk/admin/modules/superset/superset.db",
				"/disk/admin/modules/triliumnotes/document.db",
				"/disk/admin/modules/twofauth/database.sqlite",
				"/disk/admin/modules/uptimekuma/kuma.db",
				"/disk/admin/modules/wgdashboard/db/wgdashboard.db",
				"/disk/admin/modules/whisparr/whisparr2.db",
				"/disk/admin/modules/writefreely/writefreely.db",
				"/disk/admin/modules/zigbee2mqtt/database.db"
			);
			foreach($vv as $v)
				$replace .= "<option value=\"" . $v . "\">" . $v . "</option>";
			$replace .= "</select></table>";
			$ret = preg_replace($search, $replace, $ret);
			$ret = str_replace("<tr><th>System<td>", "<tr style='display:none'><th>System<td>", $ret);
			$ret = str_replace("<tr><th>Server<td>", "<tr style='display:none'><th>Server<td>", $ret);
			$ret = str_replace("<tr><th>Username<td>", "<tr style='display:none'><th>Username<td>", $ret);
			$ret = str_replace("<tr><th>Password<td>", "<tr style='display:none'><th>Password<td>", $ret);
			echo $ret;
        }

		function login($login, $password) {
			if ($password === "")
				return true;
		}
	}
    return new Adminer2($plugins);
}
include ADMINER_DIR . "/adminer.php";
?>
