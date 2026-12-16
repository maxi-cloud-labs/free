<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>WebSSH2</title>
<script>
// A one-time token from Better Auth replaces the password, sshd checks it through pam_app.so
async function onStart() {
	// /access/?ls%20-la pre-types "ls -la" in the terminal, see MAXI_CMD in /disk/admin/.bashrc
	try {
		const cmd = decodeURIComponent(location.search.slice(1));
		const hex = Array.from(new TextEncoder().encode(cmd), b => b.toString(16).padStart(2, "0")).join("");
		if (hex.length > 0 && hex.length <= 512)
			document.getElementById("idForm").action = "/ssh?env=MAXI_CMD:" + hex;
	} catch (error) {}
	// Hibernated or just started: this page is served by Apache2, webssh2 may not listen yet. A 503 goes through
	// starting.php which wakes it, so wait until /ssh answers before taking the one-time token and posting the form
	let ready = false;
	for (let i = 0; i < 120 && !ready; i++) {
		try {
			const response = await fetch("/ssh", { cache: "no-store" });
			ready = response.status !== 502 && response.status !== 503;
		} catch (error) {}
		if (!ready) {
			document.getElementById("status").textContent = "Starting...";
			await new Promise(resolve => setTimeout(resolve, 1000));
		}
	}
	if (!ready) {
		document.getElementById("status").textContent = "WebSSH2 is not starting. Please try again later.";
		return;
	}
	try {
		const response = await fetch("/_app_/auth/ssh/token", { method: "POST", body: "{}", headers: { "Content-Type":"application/json" } });
		const data = await response.json();
		if (response.ok && data["status"] === "success") {
			document.getElementById("password").value = data["token"];
			document.getElementById("idForm").submit();
			return;
		}
	} catch (error) {}
	document.getElementById("status").textContent = "Cannot connect. Please sign in again to your mAxI.cloud app.";
}
</script>
</head>
<body onload="onStart();" style="background-color:#090e1e; color:#aaaaaa">
<p id="status">Connecting...</p>
<form method="POST" action="/ssh" id="idForm">
	<input name="username" type="hidden" value="admin">
	<input name="host" type="hidden" value="localhost">
	<input name="password" id="password" type="hidden">
</form>
</body>
</html>
