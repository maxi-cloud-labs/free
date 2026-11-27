<?php
// ErrorDocument 503 of a containerized module: ask better-auth to start its container, then reload until it answers
$module = $_GET["m"] ?? "";
if (!preg_match("/^[0-9a-z_]+$/", $module))
	$module = "";
// Only the internal redirect of Apache2 sets REDIRECT_STATUS, after the permissions of the module were checked
if ($module != "" && ($_SERVER["REDIRECT_STATUS"] ?? "") == "503")
	exec("echo " . escapeshellarg(json_encode(["a" => "wake", "module" => $module])) . " | websocat -1 ws://localhost:8094 > /dev/null 2>&1");
http_response_code(503);
header("Retry-After: 3");
header("Cache-Control: no-store");
?>
<html>
<head>
<meta http-equiv="refresh" content="3">
</head>
<body>
The app "<?=htmlspecialchars($module);?>" is starting. This page reloads automatically.
</body>
</html>
