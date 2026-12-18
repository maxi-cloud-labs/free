var Module;
var thisglobal;
var initDone = false;
// The wasm instance answers only once appCreate is done: a state received before is lost (canvas stays white)
var appReady = false;
var socket = null;
var socketWanted = false;
var appDeveloper = false;

function console_log(level, ...st) {
	if (level == 0 || appDeveloper)
		console.log(...st);
}

function loadScript(src) {
	return new Promise((resolve, reject) => {
		const script = document.createElement("script");
		script.type = "text/javascript";
		script.src = src;
		script.onload = () => resolve(script);
		script.onerror = (error) => reject(error);
		document.body.appendChild(script);
	});
}

async function appInit(path, log, slave, elCanvas, data = null, lang = null) {
	if (!initDone) {
		await loadScript(path);
		initDone = true;
	}
	var argCmdLine = [];
	argCmdLine.push("-l", lang ?? navigator.language.substring(0, 2));
	if (slave)
		argCmdLine.push("-s");
	if (data)
		argCmdLine.push("-a", JSON.stringify(data));
	appReady = false;
	Module = {
		print: function(text) { console_log(log ? 0 : 1, text); },
		canvas: elCanvas,
		arguments: argCmdLine
	};
	await appCreate(Module);
	appReady = true;
}

function appButton(b, l) {
	if (!appReady)
		return;
	Module._button(b, l);
}

function appCommunicationStatus(s) {
	if (!appReady)
		return;
	Module._communicationStatus(s);
}

function appServerWriteDataHtml(data, isB64) {
	if (!initDone)
		return;
	var st;
	if (isB64)
		st = atob(data);
	else
		st = data;
	//Module.print("(JS) appServerWriteDataHtml: data#" + st + "#B64:" + isB64);
	// Screen of the hardware page, websocket only
	if (socket != null)
		socket.send(st);
}

function appServerReceiveHtml(data, doB64) {
	if (!appReady)
		return;
	//Module.print("(JS) appServerReceiveHtml: data#" + data + "#B64:" + doB64);
	var st;
	if (doB64)
		st = btoa(data);
	else
		st = data;
	var size = Module.lengthBytesUTF8(st) + 1;
	var ptr = Module._malloc(size);
	Module.stringToUTF8(st, ptr, size);
	Module._serverReceiveHtml(ptr, doB64);
	Module._free(ptr);
}

// Reconnect when the server or a proxy closes the socket, not after appConnectToggle(false)
function socketLost(s) {
	if (socket !== s)
		return;
	socket = null;
	if (thisglobal) thisglobal.connectedWS = 0;
	appCommunicationStatus(0);
	if (socketWanted)
		setTimeout(() => { if (socketWanted) appConnectToggle(true); }, 5000);
}

function appConnectToggle(onoff) {
	if (typeof onoff == "undefined")
		onoff = socket == null;
	socketWanted = onoff;
	if (!onoff && socket != null) {
		socket.close();
		socket = null;
		if (thisglobal) thisglobal.connectedWS = 0;
	}
	if (onoff && socket == null) {
		if (thisglobal) thisglobal.connectedWS = 1;
		const protocol = "ws" + (window.location.protocol === "https:" ? "s" : "") + "://";
		let host = window.location.hostname == "" || window.location.hostname == "localhost" ? "localhost:8094" : window.location.host;
		const ws = protocol + host + "/ws/";
		console_log(1, "socketInit " + ws);
		socket = new WebSocket(ws);
		socket.binaryType = "arraybuffer";
		socket.onopen = () => {
			console_log(1, "Socket onopen");
			if (thisglobal) thisglobal.connectedWS = 2;
			if (thisglobal) thisglobal.communicationEvent.next({ msg:"connection" });
		}
		const s = socket;
		socket.onerror = (e) => {
			console_log(1, "Socket onerror " + JSON.stringify(e));
			socketLost(s);
		}
		socket.onclose = (e) => {
			console_log(1, "Socket onclose");
			socketLost(s);
		}
		socket.onmessage = (msg) => {
			if (thisglobal)
				thisglobal.communicationReceive(msg.data);
			else
				appServerReceiveHtml(msg.data, 1);
		}
	}
}

function appSend(o) {
	const st = typeof(o) === "string" ? o : JSON.stringify(o);
	if (socket != null)
		socket.send(st);
}

function appRefreshScreen() {
	if (socket != null)
		socket.send(JSON.stringify({ a:"refresh-screen" }));
}

function appShutdown() {
	if (socket != null)
		socket.send(JSON.stringify({ a:"shutdown" }));
}

function appOtp(email) {
	if (socket != null)
		socket.send(JSON.stringify({ a:"otp", v:-1, e:email }));
}

function appLanguage(la) {
	if (socket != null)
		socket.send(JSON.stringify({ a:"language", l:la }));
}
