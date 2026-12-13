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
	try {
		const response = await fetch("/_app_/auth/ssh/token", { method: "POST", body: "{}", headers: { "Content-Type":"application/json" } });
		const data = await response.json();
		if (response.ok && data["status"] === "success") {
			// In a full page iframe (wetty runs with --allow-iframe): the address bar keeps /access/, without the token
			const frame = document.getElementById("frame");
			frame.onload = () => frame.contentWindow.focus();
			frame.src = url + encodeURIComponent(data["token"]) + command;
			frame.style.display = "block";
			document.getElementById("status").style.display = "none";
			return;
		}
	} catch (error) {}
	document.getElementById("status").textContent = "Cannot connect. Please sign in again to your mAxI.cloud app.";
}
</script>
</head>
<body onload="onStart();" style="background-color:#090e1e; color:#aaaaaa; margin:0">
<p id="status" style="margin:8px">Connecting...</p>
<iframe id="frame" title="Terminal" style="display:none; border:0; width:100vw; height:100vh"></iframe>
</body>
</html>
