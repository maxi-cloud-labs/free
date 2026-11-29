<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>WebSSH2</title>
<script>
// A one-time token from Better Auth replaces the password, sshd checks it through pam_app.so
async function onStart() {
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
<body onload="onStart();">
<p id="status">Connecting...</p>
<form method="POST" action="/ssh" id="idForm">
	<input name="username" type="hidden" value="admin">
	<input name="host" type="hidden" value="localhost">
	<input name="password" id="password" type="hidden">
</form>
</body>
</html>
