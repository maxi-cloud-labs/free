<?php
function store($p, $o) {
	file_put_contents($p, str_replace("    ", "\t", json_encode($o, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE)) . "\n");
}

function storeC($p, $o) {
	$json = json_encode($o, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
	$descriptorspec = [
		0 => ["pipe", "r"], // stdin
		1 => ["pipe", "w"], // stdout
	];
	$process = proc_open("brotli -q 11 -c", $descriptorspec, $pipes);
	if (is_resource($process)) {
		fwrite($pipes[0], $json);
		fclose($pipes[0]);
		$compressed = stream_get_contents($pipes[1]);
		fclose($pipes[1]);
		proc_close($process);
		file_put_contents($p, $compressed);
	}
}

if (PHP_SAPI !== "cli")
	exit;
$bypassGithub = $argc == 2 && $argv[1] == "-n";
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
$modulesHibernation = array();
$modulesContainer = array();
$modulesStatus = array();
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
		printf("\n\nIcon for %s doesn't exist\n\n", $name);
	if (isset($module["default"]["setup"]) && !file_exists($modulesPath . "/reset/" . $name . ".sh")) {
		printf("\n\nReset for %s doesn't exist but has default.setup property\n\n", $name);
		exit;
	}
	if (isset($module["default"]["setup"]) && !isset($module["default"]["setupDependencies"])) {
		printf("\n\ndefault.SetupDependencies for %s doesn't exist but has default.setup property\n\n", $name);
		exit;
	}
	if ($module["web"] === true) {
		if (isset($modulesLocalPort[$module["default"]["localPort"]])) {
			printf("\nProblem localPort %s for %s\n\n", $module["default"]["localPort"], $name);
			exit;
		}
		$modulesLocalPort[$module["default"]["localPort"]] = true;
	}
	if (file_exists($modulesPath . "/install/" . $name . ".sh"))
		array_push($modulesInstall, $name);
	if (isset($module["default"]["setup"]))
		array_push($modulesSetup, $name);
	if (isset($module["default"]["reset"]))
		array_push($modulesReset, $name);
	if (isset($module["default"]["separateSquashfs"]))
		array_push($modulesSeparateSquashfs, $name);
	if (isset($module["default"]["hibernation"]))
		array_push($modulesHibernation, $name);
	if (isset($module["default"]["container"]))
		array_push($modulesContainer, $name);
	if (isset($module["default"]["separateSquashfs"])) {
		if (!isset($module["default"]["hibernation"]) && !isset($module["default"]["container"]))
			printf("\nERROR: %s has separateSquashfs but is not hibernated or containerized\n", $name);
		else if (!isset($module["default"]["services"]))
			printf("\nERROR: %s has separateSquashfs but has no service\n", $name);
	}
	if (!isset($modulesStatus[$module["installMethod"]]))
		$modulesStatus[$module["installMethod"]] = array();
	array_push($modulesStatus[$module["installMethod"]], $name);
	if (!$bypassGithub && $module["github"] != "") {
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
	}
	$modulesDefault[$name] = $module["default"];
	if ($module["web"] == true)
		$modulesDefault[$name]["web"] = true;
	// Name of the image /disk/fs/img/<name>-<version>.img (firmware.sh, init.sh, img.sh, container.sh, starting.php): file-name safe
	if (isset($module["default"]["separateSquashfs"]))
		$modulesDefault[$name]["version"] = preg_replace("/[^A-Za-z0-9._+-]/", "_", $module["version"]);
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
printf("\n\nSTATS: Install (%d), Setup (%d), Reset (%d), SeparateSquashfs (%d), Hibernation (%d), Container (%d), Total (%d, %d ⭐)\n", count($modulesInstall), count($modulesSetup), count($modulesReset), count($modulesSeparateSquashfs), count($modulesHibernation), count($modulesContainer), $count, $starsTotal);
printf("###########################");
ksort($modulesStatus);
foreach ($modulesStatus as $k => $v)
	printf("\n%s (%d): %s\n", $k, count($v), implode(" ", $v));
printf("###########################\n");
store(__DIR__ . "/../client/src/assets/modulesmeta.json", $modulesMeta);
storeC(__DIR__ . "/../client/src/assets/modulesmeta.json.br", $modulesMeta);
store(__DIR__ . "/../client/src/assets/modulesdefault.json", $modulesDefault);
storeC(__DIR__ . "/../client/src/assets/modulesdefault.json.br", $modulesDefault);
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
?>
