#!/usr/bin/env php
<?php
if ($argc != 2) {
	printf("Need the log path\n");
	exit;
}
$logPath = $argv[1];
$in = fopen($logPath, "r");
system("rm -rf /tmp/_out; mkdir /tmp/_out");
$outMain = fopen("/tmp/_out/aall", "w");
$flag = false;
$outModule = null;
while (($line = fgets($in)) !== false) {
    if (str_starts_with($line, "Duration: ") && $outModule !== null) {
		fwrite($outModule, $line);
		fclose($outModule);
		$outModule = null;
		$flag = false;
	} else if (str_starts_with($line, "Install: ") && $outModule === null) {
		$matches = array();
		preg_match('/^Install\: ([^ ]*) .*/', $line, $matches);
		$outModule = fopen("/tmp/_out/" . $matches[1], "w");
		fwrite($outMain, $line);
		fwrite($outModule, $prevLine);
		fwrite($outModule, $line);
		$line = fgets($in);
		fwrite($outMain, $line);
		fwrite($outModule, $line);
		$flag = true;
	} else if ($flag == true) {
		fwrite($outModule, $line);
	} else
		fwrite($outMain, $line);
	$prevLine = $line;
}
fclose($outMain);
system("nemo /tmp/_out");
?>
