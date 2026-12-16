<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>WeTTY</title>
<script>
// A one-time token from Better Auth replaces the password: wetty runs sshpass + ssh admin@127.0.0.1, sshd checks it through pam_app.so
async function onStart() {
	// wetty reads pass and command from the page URL (socket.io referer)
	let url = "/ssh/admin?pass=";
	let command = "";
	// /access/?ls%20-la pre-types "ls -la" in the terminal, see MAXI_CMD in /disk/admin/.bashrc
	try {
		const cmd = decodeURIComponent(location.search.slice(1));
		const hex = Array.from(new TextEncoder().encode(cmd), b => b.toString(16).padStart(2, "0")).join("");
		if (hex.length > 0 && hex.length <= 512)
			command = "&command=" + encodeURIComponent("MAXI_CMD=" + hex + " exec bash -i");
	} catch (error) {}
	// Hibernated or just started: this page is served by Apache2, wetty may not listen yet. A 503 goes through
	// starting.php which wakes it, so wait until /ssh answers before taking the one-time token and redirecting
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
		document.getElementById("status").textContent = "WeTTY is not starting. Please try again later.";
		return;
	}
	try {
		const response = await fetch("/_app_/auth/ssh/token", { method: "POST", body: "{}", headers: { "Content-Type":"application/json" } });
		const data = await response.json();
		if (response.ok && data["status"] === "success") {
			// replace: /access/ stays out of the history, the back button doesn't take a new token. The token in the URL is one-time
			location.replace(url + encodeURIComponent(data["token"]) + command);
			return;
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
