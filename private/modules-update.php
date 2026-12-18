#!/usr/bin/env php
<?php
function store($p, $o) {
	file_put_contents($p, str_replace("    ", "\t", json_encode($o, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE)) . "\n");
}

// Cache GitHub metadata as CSV: header row is "key" followed by every column seen
function cacheGithubSerialize($path, $array) {
	$columns = [];
	foreach ($array as $subArray)
		foreach (array_keys($subArray) as $colKey)
			$columns[$colKey] = true;
	$headers = array_keys($columns);
	$fp = fopen($path, "w");
	if ($fp === false)
		return;
	fputcsv($fp, array_merge(["key"], $headers), ",", "\"", "");
	foreach ($array as $rowKey => $subArray) {
		$row = [$rowKey];
		foreach ($headers as $colKey)
			$row[] = $subArray[$colKey] ?? "";
		fputcsv($fp, $row, ",", "\"", "");
	}
	fclose($fp);
}

function cacheGithubUnSerialize($path) {
	$array = [];
	$fp = @fopen($path, "r");
	if ($fp === false)
		return $array;
	$headers = fgetcsv($fp, null, ",", "\"", "");
	if ($headers === false) {
		fclose($fp);
		return $array;
	}
	while (($row = fgetcsv($fp, null, ",", "\"", "")) !== false) {
		if ($row === [null])
			continue;
		$key = $row[0];
		$array[$key] = [];
		for ($i = 1; $i < count($headers); $i++)
			$array[$key][$headers[$i]] = $row[$i] ?? "";
		if (isset($array[$key]["githubStars"]))
			$array[$key]["githubStars"] = intval($array[$key]["githubStars"]);
	}
	fclose($fp);
	return $array;
}

if (PHP_SAPI !== "cli")
	exit;
// QA / debug only: container modules run natively with hibernation instead (modulesdefault.json only)
$noContainer = false;
$refreshGithub = $argc == 2 && $argv[1] == "-r";
if (!file_exists(__DIR__ . "/../build/github.csv"))
	$refreshGithub = true;
if (!$refreshGithub)
	$cacheGithub = cacheGithubUnSerialize(__DIR__ . "/../build/github.csv");
$pathkey = __DIR__ . "/password-githubkey.txt";
$githubAPIKey = file_get_contents($pathkey);
$modulesPath = __DIR__ . "/modules";
$files = scandir($modulesPath);
//usort($files, function($a, $b) use ($modulesPath) { $fileA = $modulesPath . DIRECTORY_SEPARATOR . $a; $fileB = $modulesPath . DIRECTORY_SEPARATOR . $b; return filemtime($fileB) - filemtime($fileA); }); //Sort by last date
$starsTotal = 0;
$modulesDefault = array();
$modulesMeta = array();
$modulesTranslationTitle = array();
$modulesTranslationDescription = array();
$modulesMarkdown = array();
$modulesKeywords = array();
$modulesInstall = array();
$modulesSetup = array();
$modulesReset = array();
$modulesSeparateSquashfs = array();
$modulesSuspend = array("never" => array(), "idle" => array());
$modulesContainer = array();
$modulesInstallMethod = array();
$errorMsg = array();
$count = 0;
foreach ($files as $file) {
    $fullPath = $modulesPath . "/" . $file;
	if ($file == "." || $file == ".." || is_dir($fullPath))
		continue;
	$data = file_get_contents($fullPath);
	$module = json_decode($data, true);
	if ($module === null) {
		printf("%s has an error\n", $fullPath);
		exit;
	}
	$name = $module["module"];
	printf("%s, ", $name);
	if (!file_exists($modulesPath . "/icons/" . $name . ".png"))
		$errorMsg[] = sprintf("ERROR: icon: %s\n", $name);
	if (!file_exists($modulesPath . "/images/" . $name . ".backdrop.jpg"))
		$errorMsg[] = sprintf("ERROR: backdrop: %s\n", $name);
	if (!file_exists($modulesPath . "/images/" . $name . ".poster.jpg"))
		$errorMsg[] = sprintf("ERROR: poster: %s\n", $name);
	if (isset($module["default"]["setup"]) && !file_exists($modulesPath . "/reset/" . $name . ".sh"))
		$errorMsg[] = sprintf("ERROR: reset: %s\n", $name);
	if (isset($module["default"]["setup"]) && !isset($module["default"]["dependencies"]))
		$errorMsg[] = sprintf("ERROR: setup: %s\n", $name);
	// The version names the image /disk/fs/img/<name>-<version>.img (firmware.sh, img.sh, container.sh, better-auth): file-name safe
	if (!preg_match("/^[A-Za-z0-9._+-]*$/", $module["version"] ?? ""))
		$errorMsg[] = sprintf("ERROR: version: %s %s\n", $name, $module["version"]);
	if (file_exists($modulesPath . "/install/" . $name . ".sh"))
		array_push($modulesInstall, $name);
	if (isset($module["default"]["setup"]))
		array_push($modulesSetup, $name);
	if (isset($module["default"]["reset"]))
		array_push($modulesReset, $name);
	if (isset($module["default"]["separateSquashfs"]))
		array_push($modulesSeparateSquashfs, $name);
	// suspendNever: always running, otherwise stopped (services) or suspended (container) when idle
	if (isset($module["default"]["suspendNever"]) && $module["default"]["suspendNever"] !== true)
		$errorMsg[] = sprintf("ERROR: suspendNever (true only): %s\n", $name);
	else if (isset($module["default"]["services"]) || isset($module["default"]["container"]) || isset($module["default"]["suspendNever"]))
		array_push($modulesSuspend[isset($module["default"]["suspendNever"]) ? "never" : "idle"], $name);
	foreach (array("hibernation", "suspend", "setupDependencies") as $k)
		if (isset($module["default"][$k]))
			$errorMsg[] = sprintf("ERROR: %s is removed (suspendNever, dependencies): %s\n", $k, $name);
	if (isset($module["default"]["container"]))
		array_push($modulesContainer, $name);
	if (isset($module["default"]["services"]) && !file_exists($modulesPath . "/reset/" . $name . ".sh")) {
		if ($name != "_core_" && $name != "frp" && $name != "betterauthstudio" && $name != "webssh2")
		$errorMsg[] = sprintf("ERROR: service/reset: %s\n", $name);
	}
	if (isset($module["default"]["separateSquashfs"])) {
		$ok = 0;
		if (isset($module["default"]["container"]))
			$ok = 1;
		else if (isset($module["default"]["services"]) && file_exists($modulesPath . "/reset/" . $name . ".sh"))
			$ok = 1;
		if ($ok != 1)
			$errorMsg[] = sprintf("ERROR: separateSquashfs: %s\n", $name);
	}
	if (!isset($modulesInstallMethod[$module["installMethod"]]))
		$modulesInstallMethod[$module["installMethod"]] = array();
	array_push($modulesInstallMethod[$module["installMethod"]], $name);
	if ($module["github"] != "")
		if ($refreshGithub) {
			$headers = array("Accept: application/json", "Authorization: Bearer " . $githubAPIKey, "X-GitHub-Api-Version: 2022-11-28", "User-Agent: X");
			$ch = curl_init("https://api.github.com/repos/" . $module["github"]);
			curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
			curl_setopt($ch, CURLOPT_RETURNTRANSFER, 1);
			$resp = curl_exec($ch);
			curl_close($ch);
			$github = json_decode($resp, true);
			$starsTotal += intval($github["stargazers_count"]);
			$module["githubStars"] = intval($github["stargazers_count"] ?? 0);
			$module["githubLicense"] = $github["license"]["name"] ?? "";
			$module["githubDescription"] = $github["description"] ?? "";
			$module["githubLanguage"] = $github["language"] ?? "";
			$cacheGithub[$name]["githubStars"] = intval($github["stargazers_count"] ?? 0);
			$cacheGithub[$name]["githubLicense"] = $github["license"]["name"] ?? "";
			$cacheGithub[$name]["githubDescription"] = $github["description"] ?? "";
			$cacheGithub[$name]["githubLanguage"] = $github["language"] ?? "";
		} else {
			$module["githubStars"] = intval($cacheGithub[$name]["githubStars"]);
			$starsTotal += intval($module["githubStars"]);
			$module["githubLicense"] = $cacheGithub[$name]["githubLicense"];
			$module["githubDescription"] = $cacheGithub[$name]["githubDescription"];
			$module["githubLanguage"] = $cacheGithub[$name]["githubLanguage"];
		}
	$modulesDefault[$name] = $module["default"];
	if ($noContainer && isset($modulesDefault[$name]["services"]) && isset($modulesDefault[$name]["container"]))
		unset($modulesDefault[$name]["container"]);
	if ($module["web"] == true)
		$modulesDefault[$name]["web"] = true;
	foreach($module["keywords"] as $k)
		$modulesKeywords[$k] =  "";
	$modulesMeta[$name] = $module;
	unset($modulesMeta[$name]["default"]);
	$modulesTranslationTitle[$module["title"]] = "";
	$modulesTranslationDescription[$module["description"]] = "";
	$modulesMarkdown[$count] = "|" . implode("|", array($module["github"] != "" ? ("[" . $module["name"] . "](https://github.com/" . $module["github"] . ")") : $module["name"], $module["title"], $module["description"], "" . number_format(intval($github["stargazers_count"] ?? 0) / 1000, 1) . "k", $module["web"] ? "web" : "terminal", $module["category"])) . "|";
	$modulesMarkdown[$count] = str_replace("0.0k", "", $modulesMarkdown[$count]);
	$count++;
}
// dependencies (set up before it, running while it runs): existing modules. A module with neither services, container nor
// proxy (PHP served by Apache2, wordpress) gets no 503 so it can't wake what it needs (mysql): its dependencies have to be never
$suspendable = function($d) {
	return !isset($d["suspendNever"]) && (isset($d["container"]) || !empty($d["services"]));
};
foreach ($modulesDefault as $name => $d) {
	foreach ($d["dependencies"] ?? array() as $dep)
		if (!isset($modulesDefault[$dep]))
			$errorMsg[] = sprintf("ERROR: dependencies: %s %s\n", $name, $dep);
		else if (empty($d["services"]) && !isset($d["container"]) && !isset($d["reverseProxy"]) && $suspendable($modulesDefault[$dep]))
			$errorMsg[] = sprintf("ERROR: dependencies: %s can't wake %s (suspendNever)\n", $name, $dep);
}
if ($refreshGithub)
	cacheGithubSerialize(__DIR__ . "/../build/github.csv", $cacheGithub);
printf("\nSTATS: Install (%d), Setup (%d), Reset (%d), SeparateSquashfs (%d), Container (%d), Never (%d), Idle (%d), Total (%d, %d ⭐)\n", count($modulesInstall), count($modulesSetup), count($modulesReset), count($modulesSeparateSquashfs), count($modulesContainer), count($modulesSuspend["never"]), count($modulesSuspend["idle"]), $count, $starsTotal);
ksort($modulesInstallMethod);
$showInstallMethod = false;
if ($showInstallMethod) {
	printf("###########################");
	foreach ($modulesInstallMethod as $k => $v)
		printf("\n%s (%d): %s\n", $k, count($v), implode(" ", $v));
	printf("###########################\n");
}
if ($noContainer)
	printf("WARNING: container modules run as services instead (QA/debug only)\n");
store(__DIR__ . "/../client/src/assets/modulesmeta.json", $modulesMeta);
store(__DIR__ . "/../client/src/assets/modulesdefault.json", $modulesDefault);
ksort($modulesTranslationTitle);
ksort($modulesTranslationDescription);
store(__DIR__ . "/../client/src/assets/i18n/modules-en.json", array( "title" => $modulesTranslationTitle, "description" => $modulesTranslationDescription));
ksort($modulesKeywords);
store(__DIR__ . "/../client/src/assets/i18n/keywords-en.json", array("keywords" => $modulesKeywords));
$modulesMarkdownHeader="|Module|Title|Description|⭐|Type|Category|\n|-|-|-|:-:|-|:-:|\n";
$modulesMarkdownFooter="\n||||" . number_format($starsTotal / 1000 / 1000, 2) . "M ⭐|||";
if (!is_dir(__DIR__ . "/../build"))
	mkdir(__DIR__ . "/../build");
file_put_contents(__DIR__ . "/../build/README-modules.md", $modulesMarkdownHeader . implode("\n", $modulesMarkdown) . $modulesMarkdownFooter);
system("cp " . __DIR__ . "/modules/reset/* " . __DIR__ . "/../rootfs/usr/local/modules/_core_/reset/");
sort($errorMsg);	
printf("%s\n", trim(implode("", $errorMsg)));
?>
