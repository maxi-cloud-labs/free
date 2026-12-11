<?php
$module = $_GET["m"] ?? "";
if (!preg_match("/^[0-9a-z_]+$/", $module))
	$module = "";
// Only the internal redirect of Apache2 sets REDIRECT_STATUS, after the permissions of the module were checked
if ($module != "" && ($_SERVER["REDIRECT_STATUS"] ?? "") == "503")
	exec("echo " . escapeshellarg(json_encode(["a" => "wake", "module" => $module])) . " | timeout 3 websocat -1 ws://localhost:8094 > /dev/null 2>&1");

// Image of a separateSquashfs module not on the disk yet: better-auth downloads it on the wake (img.sh -d), progress from its state
// Without _os_.img the initramfs booted _osfull_.img, which holds every module: nothing to download
$download = false;
if ($module != "" && file_exists("/disk/fs/img/_os_.img")) {
	$modulesDefault = json_decode(@file_get_contents("/usr/local/modules/_core_/web/assets/modulesdefault.json"), true);
	$elModule = $modulesDefault[$module] ?? [];
	if (($elModule["separateSquashfs"] ?? false) === true) {
		$name = $module . "-" . ($elModule["version"] ?? "");
		if (!file_exists("/disk/fs/img/" . $name . ".img")) {
			$download = true;
			$size = intval(@file_get_contents("/run/img/" . $name . ".size"));
			$done = intval(@filesize("/disk/fs/img/" . $name . ".img.part"));
			$progress = $size > 0 ? min(100, intval($done * 100 / $size)) : 0;
			$error = trim(@file_get_contents("/run/img/" . $name . ".error") ?: "");
		}
	}
}
http_response_code(503);
header("Retry-After: 3");
header("Cache-Control: no-store");
?>
<html>
<head>
<meta http-equiv="refresh" content="3">
</head>
<body onload="onStart();" style="background-color:#090e1e; color:white">
<div style="font-weight:bold; padding:10px;">m<span style="color:#e60013">A</span>x<span style="color:#e60013">I</span>.<span style="color:#e60013">Cloud</span></div>
<?php if ($download) { ?>
<p>The disk of the app <?=htmlspecialchars($module);?> is not present. Downloading now. Please wait...</p>
<progress value="<?=$progress;?>" max="100" style="width:300px"></progress> <?=$progress;?>%<?php if ($size > 0) { ?> (<?=intval($done / 1048576);?> / <?=intval($size / 1048576);?> MB)<?php } ?>

<?php if ($error != "") { ?>
<p><?=htmlspecialchars($error);?>. Retrying...</p>
<?php } ?>
<?php } else { ?>
The app <?=htmlspecialchars($module);?> is starting. This page reloads automatically. Please wait...
<?php } ?>
</body>
</html>
