<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Cockpit</title>
<script>
// A one-time token from Better Auth replaces the password, cockpit-session checks it through pam_app.so
async function onStart() {
	try {
		const response = await fetch("/_app_/auth/ssh/token", { method: "POST", body: "{}", headers: { "Content-Type":"application/json" } });
		const data = await response.json();
		if (response.ok && data["status"] === "success") {
			const resp = await fetch("/cockpit/login", { method: "GET", referrerPolicy: "no-referrer", headers: { "Authorization": "Basic " + btoa("admin:" + data["token"] + "\0"), "X-Superuser": "none" } });
			// "/" is redirected to /access/, so land on the overview page
			if (resp.ok) {
				location.href = "/system";
				return;
			}
		}
	} catch (error) {}
	document.getElementById("status").textContent = "Cannot connect. Please sign in again to your mAxI.cloud app.";
}
</script>
</head>
<body onload="onStart();" style="background-color:#090e1e; color:#aaaaaa">
<p id="status">Connecting...</p>
</body>
</html>
