<?php
$module = $_GET["m"] ?? "";
if (!preg_match("/^[0-9a-z_]+$/", $module))
	$module = "";
?><html>
<body>
The app "<?=htmlspecialchars($module);?>" has been disabled. Contact the administrator.
<?php
if (isset($_GET["torrent"]))
	echo "<br><br>Torrent apps are disabled. An administrator can change it in Settings.";
else if (isset($_GET["notSetup"]))
        echo "<br><br>This app has not been setup. Visit the portal with an administrator account and click on the app card. It will be automatically setup.";
?>
</body>
</html>
