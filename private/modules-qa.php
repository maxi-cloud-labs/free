#!/usr/bin/env php
<?php

$reset = array();
$fp = fopen(__DIR__ . "/../build/img/reset.csv", "r");
while (($row = fgetcsv($fp, null, ";")) !== false) {
	$reset[$row[1]] = array();
	$reset[$row[1]]["date"] = $row[0];
	$reset[$row[1]]["version"] = $row[2];
	$reset[$row[1]]["duration"] = $row[3];
	$reset[$row[1]]["ret"] = $row[4];
	$reset[$row[1]]["memory"] = $row[5];
	$reset[$row[1]]["services"] = $row[6];
	$reset[$row[1]]["errors"] = $row[6];
}
fclose($fp);

$wake = array();
$fp = fopen(__DIR__ . "/../build/img/wake.csv", "r");
while (($row = fgetcsv($fp, null, ";")) !== false) {
	$wake[$row[1]] = array();
	$wake[$row[1]]["date"] = $row[0];
	$wake[$row[1]]["type"] = $row[2];
	$wake[$row[1]]["duration"] = $row[3];
	$wake[$row[1]]["httpcode"] = $row[4];
	$wake[$row[1]]["state"] = $row[5];
}
fclose($fp);

$modulesPath = __DIR__ . "/modules";
$files = scandir($modulesPath);
$modulesDefault = array();
$modulesMeta = array();
$out = array();
$module = "module";
$out[$module] = array();
$out[$module]["test"] = "test";
$out[$module]["homepage"] = "homepage";
$out[$module]["wake (state)"] = "wake (state)";
$out[$module]["hibernation"] = "hibernation";
$out[$module]["container"] = "container";
$out[$module]["setup (s)"] = "setup (s)";
$out[$module]["wake (s)"] = "wake (s)";
$out[$module]["aiProxy"] = "aiProxy";
foreach ($files as $file) {
    $fullPath = $modulesPath . "/" . $file;
	if ($file == "." || $file == ".." || is_dir($fullPath))
		continue;
	$data = json_decode(file_get_contents($fullPath), true);
	$module = $data["module"];
	if ($data["web"] == true) {
		$out[$module] = array();
		$out[$module]["test"] = "";
		$out[$module]["homepage"] = isset($data["default"]["homepage"]) ? $data["default"]["homepage"] : "";
		$out[$module]["wake (state)"] = $wake[$module]["state"] ?? "";
		$out[$module]["hibernation"] = isset($data["default"]["hibernation"]) ? 1 : "";
		$out[$module]["container"] = isset($data["default"]["container"]) ? 1 : "";
		$out[$module]["setup (s)"] = $reset[$module]["duration"] ?? "";
		$out[$module]["wake (s)"] = $wake[$module]["duration"] ?? "";
		$out[$module]["aiProxy"] = isset($data["default"]["aiProxy"]) ? 1 : "";
	}
}
$fp = fopen("/tmp/modules.csv", "w");
foreach ($out as $key => $value)
	fwrite($fp, $key . ";" . implode(";", $value) . "\n");
fclose($fp);

system("libreoffice /tmp/modules.csv");


/*
$fp = @fopen("/tmp/modules.csv", "r");
$headers = fgetcsv($fp, null, ";");
//var_dump($headers);
while (($row = fgetcsv($fp, null, ";")) !== false) {
	$module = $row[0];
	$data = json_decode(file_get_contents("private/modules/" . $module . ".json"), true);
	$separateSquashfs = $row[4];
	$hibernation = $row[9];
	//printf("%s: separateSquashfs %d hibernation %d\n", $module, $separateSquashfs, $hibernation);
	if ($separateSquashfs == "1" && !isset($data["default"]["separateSquashfs"]))
		printf("Error separateSquashfs not set in json: %s\n", $module);
	if ($separateSquashfs != "1" && isset($data["default"]["separateSquashfs"]))
		printf("Error separateSquashfs not set in excel: %s\n", $module);
	if ($hibernation == "1" && !isset($data["default"]["hibernation"]))
		printf("Error hibernation not set in json: %s\n", $module);
	if ($hibernation != "1" && isset($data["default"]["hibernation"]))
		printf("Error hibernation not set in excel: %s\n", $module);
}
fclose($fp);
printf("\n");
$fpR = @fopen("aa/reset.csv", "r");
	while (($rowR = fgetcsv($fpR, null, ";")) !== false) {
	$moduleR = $rowR[1];
	$durationR = $rowR[3];
	$ramR = $rowR[5];
	//printf("%s: %d %d\n", $moduleR, $durationR, $ramR);
	$fp = @fopen("/tmp/modules.csv", "r");
	while (($row = fgetcsv($fp, null, ";")) !== false) {
		if ($moduleR == $row[0]) {
			$duration = $row[5];
			$ram = $row[6];
			if ($durationR != $duration)
				printf("Duration different for %s: %d %d\n", $moduleR, $duration, $durationR);
			if ($ramR != "0" && $ramR != $ram)
				printf("%s	%d\n", $moduleR, $ramR);
			break;
		}
	}
	fclose($fp);
}
fclose($fpR);
*/
