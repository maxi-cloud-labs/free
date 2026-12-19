import { mkdirSync, writeFileSync, existsSync, readFileSync, readdirSync, renameSync, chmodSync, statSync } from "fs";
import { execFile, spawn } from "child_process";
import { createInterface } from "readline";
import { pbkdf2Sync, X509Certificate } from "crypto";
import { watch } from "chokidar";
import { buildApache2Conf, buildApache2ConfBeforeSetup } from "./apache2";
import { appSend, broadcast } from "./websocket";
import { auth, initCloud } from "./auth";
import { adminPath, frpPath, webPath, jsonRead, jsonWrite, has, num, children, printArray, localIPs, suspendable, dependencies, suspendClosure, osContainerized } from "./common";

//Define
const PERFORMANCE = true;
const MAIN_DOMAIN = "maxi.cloud";
const SHORT_DOMAIN = "maxi.cloud";
const RESET = "/usr/local/modules/_core_/reset.sh";
const CONTAINER_PATH = "/usr/local/modules/_core_/container.sh";
const HIBERNATION_PATH = "/usr/local/modules/_core_/hibernation.sh";
const IMG_PATH = "/usr/local/modules/_core_/img.sh";
const imgPath = "/disk/fs/img/";
const corePath = adminPath + "_config_/_core_.json";
const aiPath = adminPath + "_config_/_ai_.json";
const modulesPath = adminPath + "_config_/_modules_.json";
const modulesDefaultPath = webPath + "assets/modulesdefault.json";
const modulesMetaPath = webPath + "assets/modulesmeta.json";

//Variables
let inSetup = false;
let ipExtern = "";
let modulesLock: Promise<void> = Promise.resolve();
const modulesWaking = new Set<string>();
// Download of a missing image (img.sh -d), followed by starting.php pages through /auth/img: token → module, module → download
const imgTokens = new Map<string, { module:string, exp:number }>();
type ImgDownload = { child, part:string, size:number, error:string, clients:Set<any>, timer, interval };
const imgDownloads = new Map<string, ImgDownload>();
let idleRunning = false;
// Last start by the check of a module kept running: a unit failing at start isn't retried every minute
const keepTried = new Map<string, number>();

//Functions
// Serialize like the modulesMutex of the C version
function withLock(fn: () => Promise<void>): Promise<void> {
	modulesLock = modulesLock.then(fn).catch((e) => console.error("modules.ts:", e));
	return modulesLock;
}

// Run a command with its output in the log, resolve with its exit code
function run(cmd: string, args: string[]): Promise<number> {
	return new Promise((resolve) => {
		const child = spawn(cmd, args, { stdio:["ignore", "inherit", "inherit"] });
		child.on("error", (e) => {
			console.error("modules.ts: " + cmd + " " + e.message);
			resolve(-1);
		});
		child.on("close", (code) => resolve(code ?? -1));
	});
}

// Run a command and resolve with its stdout, even on non-zero exit code
function capture(cmd: string, args: string[]): Promise<string> {
	return new Promise((resolve) => {
		execFile(cmd, args, (error, stdout) => resolve(stdout ?? ""));
	});
}

// Hardware feedback, only effective when app runs (PI5 board)
function logicSetup(name: string, percentage: number, translate = false) {
	appSend({ a:"setup-progress", n:name, p:percentage, t:translate ? 1 : 0 });
}

function logicMessage(message: number, ok: number) {
	appSend({ a:"message", m:message, o:ok });
}

function buzzer(n: number) {
	appSend({ a:"buzzer", n });
}

function jingle() {
	appSend({ a:"jingle" });
}

export function touchClick() {
	appSend({ a:"touch" });
}

async function serviceAction(name: string, action: string) {
	const verbs = { ReloadOrRestartUnit:"reload-or-restart", RestartUnit:"restart", StopUnit:"stop" };
	console.log("Service: " + name + " " + action);
	// Like #ifndef DESKTOP in the C version: no systemctl in development
	if (process.env.PRODUCTION !== "true")
		return;
	// --no-block: only enqueue the job, as the D-Bus call of the C version
	if (await run("systemctl", ["--no-block", verbs[action], name]) != 0)
		console.log("Failed unit " + name);
}

// 1 if active, 0 if not, -1 on error, for each service
async function serviceStates(names: string[]): Promise<number[]> {
	const lines = (await capture("systemctl", ["is-active", ...names.map((n) => n + ".service")])).trim().split("\n");
	if (lines.length != names.length)
		return names.map(() => -1);
	return lines.map((l) => l === "active" ? 1 : 0);
}

// Modules with at least one of their units active (or unknown, a failed systemctl)
async function modulesActive(names: string[], units: (name: string) => string[]): Promise<string[]> {
	const pairs = names.flatMap((name) => units(name).filter((u) => typeof u === "string").map((u) => [name, u]));
	if (pairs.length == 0)
		return [];
	const states = await serviceStates(pairs.map(([, u]) => u));
	return [...new Set(pairs.filter((_, i) => states[i] != 0).map(([name]) => name))];
}

function fqdnInit(elCore): string[] {
	const elCoreAll = elCore?.info;
	const fqdn = [elCoreAll?.name + "." + MAIN_DOMAIN, elCoreAll?.shortname + "." + SHORT_DOMAIN];
	const domain = elCoreAll?.domain;
	if (typeof domain === "string" && domain.length > 0)
		fqdn.push(domain);
	return fqdn;
}

// Before setup and without Let's Encrypt (local only cloud): self-signed certificate of the board's IPs, created again when an IP
// isn't in it anymore (DHCP) or it expires within 30 days. No IP yet (Wi-Fi reconnecting): localhost one, replaced once there is an IP
async function selfCertificate() {
	const dir = adminPath + "letsencrypt/";
	const ips = localIPs();
	try {
		const cert = new X509Certificate(readFileSync(dir + "fullchain.pem"));
		if (ips.every((ip) => cert.checkIP(ip) !== undefined) && new Date(cert.validTo).getTime() > Date.now() + 30 * 24 * 3600 * 1000)
			return;
	} catch (e) {}
	mkdirSync(dir, { recursive:true, mode:0o775 });
	const san = ips.length > 0 ? ips.map((ip) => "IP:" + ip).join(",") : "DNS:localhost,IP:127.0.0.1";
	const ret = await run("openssl", ["req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-days", "3650",
		"-subj", "/CN=" + (ips[0] ?? "localhost"), "-addext", "subjectAltName=" + san, "-addext", "basicConstraints=critical,CA:FALSE",
		"-addext", "keyUsage=critical,digitalSignature", "-addext", "extendedKeyUsage=serverAuth",
		"-keyout", dir + "privkey.pem.new", "-out", dir + "fullchain.pem.new"]);
	if (ret != 0) {
		console.error("modules.ts: self certificate failed");
		return;
	}
	chmodSync(dir + "privkey.pem.new", 0o600);
	renameSync(dir + "privkey.pem.new", dir + "privkey.pem");
	renameSync(dir + "fullchain.pem.new", dir + "fullchain.pem");
	console.log("Self certificate created for " + san);
}

async function modulesWorkApache2(elCore, modulesDefault, modules, fqdn: string[]) {
	mkdirSync(adminPath + "apache2", { recursive:true, mode:0o775 });
	if (elCore?.info?.localOnly === true)
		await selfCertificate();
	if (modules?.apache2?.overwrite === true)
		console.log("Apache2: No creation of main.conf");
	else
		buildApache2Conf(elCore, modulesDefault, modules, fqdn);
	await serviceAction("apache2.service", "ReloadOrRestartUnit");
}

function frpConf(elCore, elModule, elModule2, elModule3, fqdn: string[]): string {
	const port = num(elModule?.bindingPort);
	let st = "serverAddr = \"server.maxi.cloud\"\n" +
		"serverPort = " + port + "\n" +
		"auth.method = \"token\"\n" +
		"auth.tokenSource.type = \"file\"\n" +
		"auth.tokenSource.file.path = \"" + frpPath + "token.txt\"\n" +
		"user = \"" + elCore?.info?.name + "\"\n" +
		"metadatas.token = \"" + elModule3?.token + "\"\n" +
		"webServer.addr = \"127.0.0.1\"\n" +
		"webServer.port = 7400\n\n";
	for (const [protocol, elModuleSt] of Object.entries<any>(elModule?.protocols ?? {})) {
		const elModule2St = elModule2?.protocols?.[protocol];
		const elModule3St = elModule3?.protocols?.[protocol];
		if (elModule2St?.enabled !== true && elModuleSt?.enabled !== true)
			continue;
		const type = typeof elModuleSt?.type === "string" ? elModuleSt.type : "";
		const localPort = num(elModuleSt?.localPort);
		const remotePort = num(elModule3St?.remotePort);
		st += "[[proxies]]\nname = \"" + protocol + "\"\ntype = \"" + type + "\"\n" +
			(type.startsWith("http") ? "transport.proxyProtocolVersion = \"v2\"\n" : "") +
			"localIP = \"localhost\"\nlocalPort = " + localPort + "\n";
		if (type.startsWith("http")) {
			st += "customDomains = [\n";
			st += printArray(1, "\"", "\"", "", fqdn, "\",\n");
			st += printArray(1, "\"", "\"", "*", fqdn, "\",\n");
			st += "]\n\n";
		} else if (type === "tcpmux")
			st += "multiplexer = \"httpconnect\"\ncustomDomains = [ \"" + protocol + "." + fqdn[0] + "\" ]\n\n";
		else if (remotePort > 0)
			st += "remotePort= " + remotePort + "\n\n";
	}
	return st;
}

async function modulesWork(elCore, modulesDefault, modules, fqdn: string[]) {
	if (!has(elCore, "info")) {
		await selfCertificate();
		buildApache2ConfBeforeSetup();
		await serviceAction("apache2.service", "ReloadOrRestartUnit");
		return;
	}
	for (const [name, elModule] of Object.entries<any>(modulesDefault ?? {})) {
		if (name === "apache2")
			await modulesWorkApache2(elCore, modulesDefault, modules, fqdn);
		else if (name === "frp" && ((typeof elCore?.server === "string" && elCore.server != "") || elCore?.info?.localOnly === true))
			// The cloud VM is reached directly, a local only cloud has no frp token: frp.service is enabled in the image, stop it
			await serviceAction("frp.service", "StopUnit");
		else if (name === "frp") {
			mkdirSync(adminPath + "frp", { recursive:true, mode:0o775 });
			try {
				writeFileSync(adminPath + "frp/frpc.toml", frpConf(elCore, elModule, modules?.frp, elCore?.frp, fqdn), "utf-8");
			} catch (e) {
				console.error("modules.ts: frpc.toml", e);
			}
			await serviceAction("frp.service", "RestartUnit");
		} else if (has(elModule, "services")) {
			const elModule2 = modules?.[name];
			if (has(elModule2, "setupDone")) {
				const elEnabled = has(elModule2, "enabled") ? elModule2.enabled : elModule.enabled;
				const services = children(elModule.services).filter((s) => typeof s === "string");
				const states = await serviceStates(services);
				services.forEach((service, i) => {
					if (states[i] != (elEnabled === true ? 1 : 0))
						console.log("Should " + (elEnabled === true ? "ReloadOrRestartUnit" : "StopUnit") + " " + service);
				});
			}
		}
	}
}

function modulesInit_(apache2Only: boolean): Promise<void> {
	return withLock(async () => {
		console.log("moduleInit_");
		const _core_ = jsonRead(corePath) ?? {};
		const modulesDefault = jsonRead(modulesDefaultPath);
		const modules = jsonRead(modulesPath) ?? {};
		const fqdn = fqdnInit(_core_);
		// Before setup, apache2 only refresh also needs the configuration before setup
		if (apache2Only && has(_core_, "info"))
			await modulesWorkApache2(_core_, modulesDefault, modules, fqdn);
		else
			await modulesWork(_core_, modulesDefault, modules, fqdn);
	});
}

export function modulesInit() {
	if (inSetup)
		return;
	modulesInit_(false);
}

export function modulesInitA2o() {
	if (inSetup)
		return;
	modulesInit_(true);
}

// Called on any change of _modules_.json, as the inotify watch of the C version
export function modulesWatch() {
	watch(modulesPath, { persistent:true }).on("change", () => { console.log("modulesWatch triggered"); modulesInitA2o(); } );
}

export function moduleSetupDone(moduleSt) {
	if (typeof moduleSt !== "string" || moduleSt.length == 0)
		return;
	withLock(async () => {
		const modules = jsonRead(modulesPath) ?? {};
		if (modules[moduleSt]?.setupDone !== true) {
			modules[moduleSt] = { ...modules[moduleSt], setupDone:true };
			jsonWrite(modules, modulesPath);
		}
	});
}

const IDLE_SECONDS = 300;

// Established TCP connections, one ss for every module: local address and port, peer ("[::ffff:a.b.c.d]:p" → "a.b.c.d" and p)
// and the cgroup of the socket ("/system.slice/ragflow.service"), readable without root
async function tcpEstablished(): Promise<{ local:string, port:number, peer:string, peerPort:number, cgroup:string }[]> {
	const addr = (st: string) => st.slice(0, st.lastIndexOf(":")).replace(/^\[(::ffff:)?/, "").replace(/\]$/, "");
	const port = (st: string) => Number(st.slice(st.lastIndexOf(":") + 1));
	return (await capture("ss", ["-Htn", "--cgroup", "state", "established"])).split("\n").map((l) => l.trim().split(/\s+/)).filter((c) => c.length >= 4).map((c) => ({
		local:addr(c[2]),
		port:port(c[2]),
		peer:addr(c[3]),
		peerPort:port(c[3]),
		cgroup:c.find((f) => f.startsWith("cgroup:"))?.slice(7) ?? ""
	}));
}

// A connection to the ports of a module from a client other than its own services: ragflow (syncer, ingestor, api) keeps
// connections open to its admin port, a module would never be idle. The client socket is local (loopback), its cgroup gives its unit
function moduleConnected(tcp: Awaited<ReturnType<typeof tcpEstablished>>, ports: number[], services: string[]): boolean {
	const units = services.map((u) => "/" + u.replace(/\.service$/, "") + ".service");
	return tcp.some((c) => {
		if (!ports.includes(c.port))
			return false;
		const client = tcp.find((d) => d.local === c.peer && d.port === c.peerPort);
		return !client || !units.some((u) => client.cgroup.endsWith(u));
	});
}

// The one idleness rule of the suspendable modules (services or container): its reset isn't running, no request in its Apache2 log
// for IDLE_SECONDS and no established connection (to the ports of its services, or to its container). Forced: only its reset
function moduleIdle(name: string, resets: string, connected: boolean, force: boolean): boolean {
	// Its reset starts and uses the services for minutes (migrations, admin), before any request in its log
	if (resets.includes("/_core_/reset/" + name + ".sh"))
		return false;
	if (force)
		return true;
	try {
		if (Date.now() - statSync("/var/log/apache2/module-" + name + ".log").mtimeMs < IDLE_SECONDS * 1000)
			return false;
	} catch (e) {}
	return !connected;
}

// Stop the services or suspend the container of the idle modules (IDLE_SECONDS): every minute (modulesIdleWatch), or now on
// demand (try-suspend). Forced (force-suspend): all of them, idle or not. Never stopped: suspendNever, the user's noSuspend
// and the DNS filter of Settings, the dependencies (closure) of a module kept running or whose reset runs. Started first:
// those kept by the user or the DNS (services not started at boot) and a dependency stopped under a running module (a
// systemctl start). One check at a time, none during a setup
async function modulesSuspend(force: boolean) {
	if (process.env.PRODUCTION !== "true" || inSetup)
		return;
	if (idleRunning) {
		if (force)
			console.log("modulesSuspendForce: a check is running, not forced");
		return;
	}
	idleRunning = true;
	try {
		const modulesDefault = jsonRead(modulesDefaultPath) ?? {};
		const modules = jsonRead(modulesPath) ?? {};
		const containerized = (name: string) => has(modulesDefault[name], "container");
		// Running modules, suspendNever or not: a suspendNever one keeps its dependencies running
		const namesS = Object.keys(modulesDefault).filter((name) => !containerized(name) && children(modulesDefault[name]?.services).length > 0);
		const namesC = Object.keys(modulesDefault).filter(containerized);
		const runningS = await modulesActive(namesS, (name) => children(modulesDefault[name]?.services));
		// Scenario hardware: their fc-<module> unit runs here
		// Scenario server, in the _os_ container (server_run on Firecracker, agent socket on gVisor): the units are the host's,
		// container.sh -l asks it
		const osIsContainerized = osContainerized();
		let runningC: string[] = [];
		if (namesC.length > 0 && osIsContainerized) {
			const running = (await capture("sudo", [CONTAINER_PATH, "-l"])).split("\n").map((l) => l.trim().split(/\s+/)).filter((c) => c[1] === "running").map((c) => c[0]);
			runningC = namesC.filter((name) => running.includes(name));
		} else if (namesC.length > 0)
			runningC = await modulesActive(namesC, (name) => ["fc-" + name]);
		const running = [...runningS, ...runningC];
		// IP of a container: 10.<cloudID / 256>.<cloudID % 256>.<container.id>
		// No cloud ID (as cloudNet of container.sh): no IP to check the connections, so no container is suspended
		const _core_ = jsonRead(corePath) ?? {};
		const cloudID = _core_?.info?.cloudID;
		const userNoSuspend = (name: string) => modules[name]?.noSuspend === true || _core_?.dns === name;
		const setUp = (name: string) => !has(modulesDefault[name], "setup") || modules[name]?.setupDone === true;
		const missing = (name: string) => [...suspendClosure(modulesDefault, name), name].some((n) => suspendable(modulesDefault[n]) && setUp(n) && !running.includes(n));
		const enabled = (name: string) => (has(modules[name], "enabled") ? modules[name].enabled : modulesDefault[name]?.enabled) === true;
		const keep = Object.keys(modulesDefault).filter((name) => suspendable(modulesDefault[name]) && userNoSuspend(name) && setUp(name) && enabled(name));
		const start = [...new Set([...keep, ...running])].filter((name) => missing(name) && Date.now() - (keepTried.get(name) ?? 0) > 10 * 60 * 1000);
		let resets = start.length > 0 ? await capture("pgrep", ["-af", "/_core_/reset/"]) : "";
		// Not during its reset (it stops and starts its services) nor during the reset of a dependency
		for (const name of start)
			if (![...suspendClosure(modulesDefault, name), name].some((n) => resets.includes("/_core_/reset/" + n + ".sh"))) {
				console.log("Starting kept " + name);
				keepTried.set(name, Date.now());
				await moduleWake(name);
			}
		const candidates = running.filter((name) => suspendable(modulesDefault[name]) && !userNoSuspend(name) && (!containerized(name) || !osIsContainerized || typeof cloudID === "number"));
		// Nothing to stop: no ss nor pgrep every minute
		if (candidates.length == 0)
			return;

		const tcp = await tcpEstablished();
		if (start.length == 0)
			resets = await capture("pgrep", ["-af", "/_core_/reset/"]);
		const connected = (name: string) => {
			// Scenario hardware: the sandbox is on the network of the host, its ports as a native module
			if (containerized(name) && osIsContainerized) {
				const ip = "10." + Math.floor(cloudID / 256) + "." + (cloudID % 256) + "." + num(modulesDefault[name]?.container?.id);
				return tcp.some((c) => c.peer === ip);
			}
			const ports = children(modulesDefault[name]?.reverseProxy).map((r) => num(r?.port));
			// A sandbox talking to itself (its processes are in the unit fc-<module>) is not a client
			const services = containerized(name) ? ["fc-" + name] : children(modulesDefault[name]?.services).filter((u) => typeof u === "string");
			return moduleConnected(tcp, ports, services);
		};
		const stop = new Set(candidates.filter((name) => moduleIdle(name, resets, connected(name), force)));
		// Kept: the dependencies of the modules still running (seerr keeps jellyfin, langfuse clickhouse) and of a running
		// reset (it starts them, reset.sh), to a fixpoint: a dependency kept keeps its own
		const resetting = Object.keys(modulesDefault).filter((name) => resets.includes("/_core_/reset/" + name + ".sh"));
		for (let changed = true; changed;) {
			changed = false;
			const needed = new Set([...running.filter((name) => !stop.has(name)), ...resetting].flatMap((name) => suspendClosure(modulesDefault, name)));
			for (const name of [...stop])
				if (needed.has(name)) {
					stop.delete(name);
					changed = true;
				}
		}
		// A module before its dependencies (a longer closure)
		for (const name of [...stop].sort((a, b) => suspendClosure(modulesDefault, b).length - suspendClosure(modulesDefault, a).length)) {
			console.log((force ? "Stopping " : "Stopping idle ") + name);
			await run("sudo", [containerized(name) ? CONTAINER_PATH : HIBERNATION_PATH, "-s", name]);
		}
	} finally {
		idleRunning = false;
	}
}

export function modulesIdleCheck() {
	return modulesSuspend(false);
}

export function modulesSuspendForce() {
	return modulesSuspend(true);
}

export function modulesIdleWatch() {
	if (process.env.PRODUCTION !== "true")
		return;
	// Soon after the start too (after modulesSetup2Resume): the modules kept running (noSuspend, DNS filter) don't start at boot
	setTimeout(modulesIdleCheck, 10 * 1000);
	setInterval(modulesIdleCheck, 60 * 1000);
}

// Start (services) or resume (container) an enabled module and the stopped modules it needs, its dependencies first, asked
// by /_app_/starting.php on every reload, or by the idle check (kept running). Starting an active unit does nothing
export async function moduleWake(name) {
	if (typeof name !== "string" || !/^[0-9a-z_]+$/.test(name) || modulesWaking.has(name))
		return;
	const modulesDefault = jsonRead(modulesDefaultPath) ?? {};
	const elModule = modulesDefault[name];
	const elModule2 = jsonRead(modulesPath)?.[name];
	const elEnabled = has(elModule2, "enabled") ? elModule2.enabled : elModule?.enabled;
	const wake = [...suspendClosure(modulesDefault, name), name].filter((n) => suspendable(modulesDefault[n]));
	if (wake.length == 0 || elEnabled !== true)
		return;
	// Two wakes at once would recreate the tap under the VM just started
	modulesWaking.add(name);
	if (!imgMissing(name, elModule))
		for (const n of wake)
			if (!imgMissing(n, modulesDefault[n]))
				await run("sudo", [has(modulesDefault[n], "container") ? CONTAINER_PATH : HIBERNATION_PATH, "-w", n]);
	modulesWaking.delete(name);
}

// separateSquashfs module not in /usr/local/modules
function imgMissing(name: string, elModule): boolean {
	if (elModule?.separateSquashfs !== true)
		return false;
	try {
		return readdirSync("/usr/local/modules/" + name).length === 0;
	} catch {
		return true;
	}
}

// Token sent by starting.php with its wake: the page passed the permissions of the module in Apache2, its EventSource can follow the download
export function imgToken(token, name) {
	if (typeof token !== "string" || !/^[0-9a-f]{32}$/.test(token) || typeof name !== "string" || !/^[0-9a-z_]+$/.test(name))
		return;
	const now = Date.now();
	for (const [t, el] of imgTokens)
		if (el.exp < now)
			imgTokens.delete(t);
	// Reusable: the EventSource reconnects with it after a network loss
	imgTokens.set(token, { module:name, exp:now + 10 * 60 * 1000 });
}

function imgSend(res, event: string, data) {
	res.write("event: " + event + "\ndata: " + JSON.stringify(data) + "\n\n");
}

// GET /auth/img?t=<token> (Server-Sent Events): starts the download of the image, or follows the one running
// Stopped (img.sh killed, the .part resumed by the next one) 30 s after the last page following it was closed
export function imgDownload(req, res) {
	const el = imgTokens.get(String(req.query.t ?? ""));
	if (el === undefined || el.exp < Date.now()) {
		res.status(403).end();
		return;
	}
	const name = el.module;
	const elModule = jsonRead(modulesDefaultPath)?.[name];
	res.writeHead(200, { "Content-Type":"text/event-stream", "Cache-Control":"no-store" });
	if (!imgMissing(name, elModule)) {
		imgSend(res, "done", {});
		res.end();
		return;
	}
	let d = imgDownloads.get(name);
	if (d === undefined) {
		const child = spawn("sudo", [IMG_PATH, "-d", name], { stdio:["ignore", "pipe", "inherit"] });
		const dl:ImgDownload = { child, part:imgPath + name + "-" + jsonRead(modulesMetaPath)?.[name]?.version + ".img.part", size:0, error:"", clients:new Set<any>(), timer:null, interval:null };
		// img.sh prints "size <bytes>", then its error message on failure
		createInterface({ input:child.stdout }).on("line", (line) => {
			console.log("img.sh " + name + ": " + line);
			const m = line.match(/^size (\d+)$/);
			if (m)
				dl.size = Number(m[1]);
			else
				dl.error = line;
		});
		dl.interval = setInterval(() => {
			let done = 0;
			try {
				done = statSync(dl.part).size;
			} catch (e) {}
			for (const client of dl.clients)
				imgSend(client, "progress", { done, size:dl.size });
		}, 1000);
		child.on("error", (e) => console.error("modules.ts: img.sh " + e.message));
		child.on("close", (code) => {
			clearInterval(dl.interval);
			clearTimeout(dl.timer);
			imgDownloads.delete(name);
			for (const client of dl.clients) {
				if (code === 0)
					imgSend(client, "done", {});
				else
					imgSend(client, "fail", { message:dl.error || "Download failed" });
				client.end();
			}
		});
		imgDownloads.set(name, dl);
		d = dl;
	}
	const dl = d;
	clearTimeout(dl.timer);
	dl.timer = null;
	dl.clients.add(res);
	req.on("close", () => {
		dl.clients.delete(res);
		if (dl.clients.size == 0 && imgDownloads.get(name) === dl)
			dl.timer = setTimeout(() => dl.child.kill("SIGTERM"), 10 * 1000);
	});
}

async function setupOne(i: number, total: number, name: string, root: number, modules) {
	const start = Date.now();
	const p = Math.min(99, Math.max(1, Math.floor(i * 100 / total)));
	logicSetup(name, p);
	broadcast({ a:"status", progress:p, module:name, state:"start" });
	// Counted before the reset: a reset that failed or was interrupted (reboot, crash) is tried once more
	modules[name] = { ...modules[name], setupAttempts:(modules[name]?.setupAttempts ?? 0) + 1 };
	jsonWrite(modules, modulesPath);
	// -S: called by the setup, reset.sh then stops a hibernating module so that a full setup doesn't exhaust the RAM
	const args = [RESET, "-S", "-u", String(root), name];
	// A failed reset is not done: tried again at the next setup, and not hidden behind a module that depends on it
	if (await run("sudo", args) != 0) {
		console.log("Setup " + name + ": failed");
		broadcast({ a:"status", module:name, state:"error" });
		return;
	}
	delete modules[name].setupAttempts;
	modules[name].setupDone = true;
	jsonWrite(modules, modulesPath);
	if (PERFORMANCE)
		console.log("Setup " + name + ": " + ((Date.now() - start) / 1000).toFixed(1) + "s");
}

// Done, or failed or interrupted twice (a reset that reboots the board would loop): skipped by the setup, a reset from
// the module page still runs it
const setupSkipped = new Set<string>();
function setupDone(modules, name: string): boolean {
	if (modules?.[name]?.setupDone === true)
		return true;
	if ((modules?.[name]?.setupAttempts ?? 0) < 2)
		return false;
	if (!setupSkipped.has(name))
		console.log("Setup " + name + ": skipped after 2 attempts");
	setupSkipped.add(name);
	return true;
}

async function setupLoop(counter: { i:number }, total: number, _core_, modulesDefault, modules, fqdn: string[], priority: boolean) {
	for (const [name, elModule] of Object.entries<any>(modulesDefault ?? {})) {
		if (!has(elModule, "setup") || has(elModule, "setupPriority") != priority)
			continue;
		for (const dep of dependencies(elModule)) {
			const elModuleDep = modulesDefault[dep];
			if (has(elModuleDep, "setup") && !setupDone(modules, dep)) {
				await setupOne(counter.i++, total, dep, has(elModuleDep, "setupRoot") ? 1 : 0, modules);
				buildApache2Conf(_core_, modulesDefault, modules, fqdn);
				await serviceAction("apache2.service", "ReloadOrRestartUnit");
			}
		}
		if (!setupDone(modules, name)) {
			await setupOne(counter.i++, total, name, has(elModule, "setupRoot") ? 1 : 0, modules);
			buildApache2Conf(_core_, modulesDefault, modules, fqdn);
			await serviceAction("apache2.service", "ReloadOrRestartUnit");
		}
	}
}

async function wifiCallback() {
	console.log("WifiCallback");
	if (!inSetup) {
		console.log("Reinit Better Auth");
		try {
			await initCloud();
		} catch (e) {
			console.error("modules.ts: initCloud", e);
		}
		modulesInit();
	}
}

// Add and activate the Wi-Fi connection, cb called once done (successfully or not)
// The new network is tried as preconfigured-new: on failure, a previous preconfigured comes back (settings page),
// without one (setup) the new one is kept so that it connects once the network is there
export function wifiAddActivate(ssid, pwd, cb?: (ok: boolean) => void): boolean {
	if (typeof ssid !== "string" || typeof pwd !== "string" || ssid.length == 0 || ssid.length > 32)
		return false;
	// Empty password: open network
	if (pwd.length > 0 && (pwd.length < 8 || pwd.length > 63)) {
		console.log("Passphrase must be between 8 and 63 characters");
		return false;
	}
	const args = ["connection", "add", "type", "wifi", "con-name", "preconfigured-new", "ssid", ssid, "802-11-wireless.mode", "infrastructure", "ipv4.method", "auto"];
	// Pass the WPA PSK rather than the passphrase, as the C version did
	if (pwd.length > 0)
		args.push("wifi-sec.key-mgmt", "wpa-psk", "wifi-sec.psk", pbkdf2Sync(pwd, ssid, 4096, 32, "sha1").toString("hex"));
	(async () => {
		await capture("nmcli", ["connection", "delete", "preconfigured-new"]);
		const old = (await capture("nmcli", ["-t", "-f", "NAME", "connection", "show"])).split("\n").includes("preconfigured");
		let ret = await run("nmcli", args);
		if (ret == 0)
			ret = await run("nmcli", ["connection", "up", "preconfigured-new"]);
		if (ret == 0 || !old) {
			await capture("nmcli", ["connection", "delete", "preconfigured"]);
			await run("nmcli", ["connection", "modify", "preconfigured-new", "connection.id", "preconfigured"]);
		} else {
			await capture("nmcli", ["connection", "delete", "preconfigured-new"]);
			await run("nmcli", ["connection", "up", "preconfigured"]);
		}
		console.log("WiFi: " + (ret == 0 ? "Connected" : "Failed to connect" + (old ? ", previous network restored" : "")));
		if (cb)
			cb(ret == 0);
	})();
	return true;
}

// Wi-Fi of the settings page: device present, SSID and signal of the current network
export async function wifiStatus() {
	const devices = await capture("nmcli", ["-t", "-f", "DEVICE,TYPE", "device"]);
	if (!devices.split("\n").some(line => line.endsWith(":wifi")))
		return { device:false, ssid:"", strength:0 };
	const out = await capture("nmcli", ["-t", "-f", "ACTIVE,SSID,SIGNAL", "device", "wifi", "list", "--rescan", "no"]);
	for (const line of out.split("\n")) {
		const match = line.match(/^yes:(.*):(\d+)$/);
		if (match)
			return { device:true, ssid:match[1].replace(/\\(.)/g, "$1"), strength:parseInt(match[2]) };
	}
	return { device:true, ssid:"", strength:0 };
}

export async function wifiScan() {
	const ssids: { ssid:string, strength:number }[] = [];
	const out = await capture("nmcli", ["-t", "-f", "SSID,SIGNAL", "device", "wifi", "list", "--rescan", "auto"]);
	for (const line of out.split("\n")) {
		// Terse mode escapes ':' and '\' in values
		const match = line.match(/^(.*):(\d+)$/);
		if (!match || match[1].length == 0)
			continue;
		const ssid = match[1].replace(/\\(.)/g, "$1");
		console.log("Wifi: " + ssid + " (strength: " + match[2] + "%)");
		ssids.push({ ssid, strength:parseInt(match[2]) });
	}
	return { ssids };
}

export async function modulesSetup1(elSetup1, doSetup2: boolean) {
	if (inSetup) {
		console.log("modulesSetup1 not run because inSetup");
		return;
	}
	if (has(jsonRead(corePath), "info")) {
		console.log("modulesSetup1 not run because _core_.info exists");
		return;
	}
	const elCore = elSetup1?._core_;
	if (elCore === null || typeof elCore !== "object") {
		console.log("modulesSetup1 not run because _core_ is missing");
		return;
	}
	inSetup = true;
	try {
		logicSetup("Initialization", 0, true);
		// Are we on hardware or server?
		const server = elCore.server != "";
		console.log("modulesSetup1: Scenario " + (server ? "server" : "hardware"));
		if (server)
			await run("sudo", [RESET, "-s", "0"]);
		else {
			const timezone = elCore.hardware?.timezone;
			if (typeof timezone === "string" && timezone.length > 0)
				await run("sudo", [RESET, "-t", timezone]);
			const wifi = elCore.hardware.wifi;
			if (wifi?.ssid && typeof wifi.password === "string")
				wifiAddActivate(wifi.ssid, wifi.password, wifiCallback);
			await run("sudo", [RESET, "-s", elCore.security?.adminSudo === true ? "1" : "0"]);
		}
		if (has(elCore, "info"))
			elCore.info.setup = "progress1";
		// Token of the cloud on maxi.cloud kept in _ai_.json (0600): _core_.json is sent to the browser in the session
		if (typeof elCore.aiToken === "string" && elCore.aiToken != "") {
			const ai = jsonRead(aiPath) ?? {};
			ai.keys = { ...ai.keys, maxi:elCore.aiToken };
			writeFileSync(aiPath, JSON.stringify(ai, null, "\t"), { encoding:"utf-8", mode:0o600 });
			chmodSync(aiPath, 0o600);
		}
		delete elCore.aiToken;
		jsonWrite(elCore, corePath);

		mkdirSync(adminPath + "letsencrypt", { recursive:true, mode:0o775 });
		const fullchain = elSetup1.letsencrypt?.fullchain;
		const privkey = elSetup1.letsencrypt?.privatekey;
		try {
			if (typeof fullchain === "string" && fullchain.length > 0 && typeof privkey === "string" && privkey.length > 0) {
				writeFileSync(adminPath + "letsencrypt/fullchain.pem", fullchain, "utf-8");
				writeFileSync(adminPath + "letsencrypt/privkey.pem", privkey, { encoding:"utf-8", mode:0o600 });
			} else
				await selfCertificate();
		} catch (e) {
			console.error("modules.ts: letsencrypt", e);
		}

		try {
			await auth.api.signUpEmail({ body:elSetup1.betterauth ?? {} });
		} catch (e) {
			console.error("modules.ts: sign-up", e);
		}

		const modulesDefault = jsonRead(modulesDefaultPath);
		const modules = jsonRead(modulesPath) ?? {};
		let total = 1;
		for (const elModule of children(modulesDefault))
			if (elModule?.setup === true && has(elModule, "setupPriority"))
				total++;
		const fqdn = fqdnInit(elCore);
		await setupLoop({ i:1 }, total, elCore, modulesDefault, modules, fqdn, true);
		jsonWrite(modules, modulesPath);
		logicSetup("Finalization", 100, true);
		buzzer(1);
	} catch (e) {
		console.error("modules.ts: modulesSetup1", e);
		inSetup = false;
		return;
	}
	if (doSetup2)
		await modulesSetup2_();
	else {
		if (has(elCore, "info"))
			elCore.info.setup = "done1";
		jsonWrite(elCore, corePath);
		await modulesInit_(false);
		// Not enabled yet: restart app so that it reads done1 and doesn't start BLE (frees the adapter for home-assistant)
		// The restart clears the screen, so the message below would have to be sent again once app reconnects on app.sock
		//await serviceAction("hardware-app.service", "RestartUnit");
		logicMessage(1, 1);
		inSetup = false;
	}
}

async function modulesSetup2_() {
	const elCore = jsonRead(corePath);
	if (elCore?.info?.setup === "done2") {
		console.log("modulesSetup2: Doing nothing");
		inSetup = false;
		return;
	}
	if (!has(elCore, "info")) {
		console.log("modulesSetup2 not run because _core_.info is missing");
		inSetup = false;
		return;
	}
	inSetup = true;
	try {
		elCore.info.setup = "progress2";
		jsonWrite(elCore, corePath);
		const modulesDefault = jsonRead(modulesDefaultPath);
		const modules = jsonRead(modulesPath) ?? {};
		const fqdn = fqdnInit(elCore);
		let total = 1;
		for (const elModule of children(modulesDefault))
			if (elModule?.setup === true && !has(elModule, "setupPriority"))
				total++;
		await setupLoop({ i:1 }, total, elCore, modulesDefault, modules, fqdn, false);
		jsonWrite(modules, modulesPath);
		logicSetup("Finalization", 100, true);
		elCore.info.setup = "done2";
		jsonWrite(elCore, corePath);
		broadcast({ a:"status", progress:100, module:"_setup_", state:"finish" });
		jingle();
		logicMessage(1, 1);
	} catch (e) {
		console.error("modules.ts: modulesSetup2", e);
	}
	inSetup = false;
}

// A setup2 interrupted by a reboot or a crash of better-auth goes on where it stopped
export function modulesSetup2Resume() {
	if (jsonRead(corePath)?.info?.setup !== "progress2")
		return;
	console.log("modulesSetup2: resume");
	modulesSetup2();
}

export function modulesSetup2() {
	if (inSetup) {
		console.log("modulesSetup2 not run because inSetup");
		return;
	}
	modulesSetup2_();
}
