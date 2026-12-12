<?php
$module = $_GET["m"] ?? "";
if (!preg_match("/^[0-9a-z_]+$/", $module))
	$module = "";

// Image of a separateSquashfs module not on the disk yet: this page downloads it through better-auth (/_app_/auth/img), then reloads
// Without _os_.img the initramfs booted _osfull_.img, which holds every module: nothing to download
$download = false;
if ($module != "" && file_exists("/disk/fs/img/_os_.img")) {
	$modulesDefault = json_decode(@file_get_contents("/usr/local/modules/_core_/web/assets/modulesdefault.json"), true);
	$elModule = $modulesDefault[$module] ?? [];
	if (($elModule["separateSquashfs"] ?? false) === true && !file_exists("/disk/fs/img/" . $module . "-" . ($elModule["version"] ?? "") . ".img"))
		$download = true;
}

// Only the internal redirect of Apache2 sets REDIRECT_STATUS, after the permissions of the module were checked
// The token of the wake lets the EventSource of this page start and follow the download
$token = "";
if ($module != "" && ($_SERVER["REDIRECT_STATUS"] ?? "") == "503") {
	$message = ["a" => "wake", "module" => $module];
	if ($download) {
		$token = bin2hex(random_bytes(16));
		$message["t"] = $token;
	}
	exec("echo " . escapeshellarg(json_encode($message)) . " | timeout 3 websocat -1 ws://localhost:8094 > /dev/null 2>&1");
}
http_response_code(503);
header("Retry-After: 3");
header("Cache-Control: no-store");
?>
<html>
<head>
<?php if ($token == "") { ?>
<meta http-equiv="refresh" content="3">
<?php } ?>
</head>
<body onload="onStart();" style="background-color:#090e1e; color:white">
<div style="font-weight:bold; padding:10px;">m<span style="color:#e60013">A</span>x<span style="color:#e60013">I</span>.<span style="color:#e60013">Cloud</span></div>
<?php if ($download) { ?>
<p>The disk of the app <?=htmlspecialchars($module);?> is not present. Downloading now. Please wait...</p>
<progress id="progress" value="0" max="100" style="width:300px"></progress> <span id="percent">0%</span>
<p id="error"></p>
<button id="retry" style="display:none" onclick="location.reload();">Retry</button>
<?php if ($token != "") { ?>
<script>
// Closing this page stops the download 30 s later, reopening it resumes the download
const source = new EventSource("/_app_/auth/img?t=<?=$token;?>");
source.addEventListener("progress", (e) => {
	const d = JSON.parse(e.data);
	const p = d.size > 0 ? Math.min(100, Math.floor(d.done * 100 / d.size)) : 0;
	document.getElementById("progress").value = p;
	document.getElementById("percent").textContent = p + "%" + (d.size > 0 ? " (" + Math.floor(d.done / 1048576) + " / " + Math.floor(d.size / 1048576) + " MB)" : "");
});
// Image mounted: the reload wakes the module
source.addEventListener("done", () => {
	source.close();
	location.reload();
});
source.addEventListener("fail", (e) => {
	source.close();
	document.getElementById("error").textContent = JSON.parse(e.data).message;
	document.getElementById("retry").style.display = "";
});
// Refused (token expired, better-auth restarted): a reload gets a new token. A network loss reconnects by itself
source.onerror = () => {
	if (source.readyState === EventSource.CLOSED)
		setTimeout(() => location.reload(), 3000);
};
</script>
<?php } ?>
<?php } else { ?>
The app <?=htmlspecialchars($module);?> is starting. This page reloads automatically. Please wait...
<?php } ?>
</body>
</html>
