import { existsSync, statSync, readFileSync, readdirSync, writeFileSync, chmodSync } from "fs";
import { execSync, execFile } from "child_process";
import { promisify } from "util";
import { randomBytes, X509Certificate } from "crypto";
import { watch, FSWatcher } from "chokidar";
import { totalmem, networkInterfaces } from "os";
import { importJWK, KeyObject, exportSPKI } from "jose";
import { fsSize, currentLoad, mem, networkStats } from "systeminformation";
import { betterAuth, BetterAuthPlugin } from "better-auth";
import { APIError, createAuthEndpoint, createAuthMiddleware, sensitiveSessionMiddleware } from "better-auth/api";
import { username, customSession, emailOTP, magicLink, twoFactor, haveIBeenPwned, admin, jwt } from "better-auth/plugins";
import { sendMagicLinkEmail, sendVerificationEmail, sendPasswordResetVerificationEmail, sendSignInNotification, sendSignInOTP, sendVerificationEmailURL } from "./email";
import { folderAndChildren } from "./tree";
import { communicationReceive } from "./communication";
import { modulesInitA2o } from "./modules";
import { broadcast } from "./websocket";
import { webPath, jsonRead } from "./common";
import Database from "better-sqlite3";
import "dotenv/config";

//Variables
export const port = 8091;
const statusDemo = process.env.PRODUCTION === "true" ? false : true;
const adminPath = (process.env.PRODUCTION === "true" ? "" : "../rootfs") + "/disk/admin/modules/";
const secretPath = adminPath + "betterauth/secret.txt";
const jwkPath = adminPath + "betterauth/jwk-pub.pem";
const databasePath = adminPath + "betterauth/database.sqlite";
const corePath = adminPath + "_config_/_core_.json";
export let _core_ = JSON.parse(readFileSync(corePath, "utf-8"));
const aiProvidersPath = (process.env.PRODUCTION === "true" ? "" : "../rootfs") + "/usr/local/modules/_core_/aiproviders.json";
const aiProviders = JSON.parse(readFileSync(aiProvidersPath, "utf-8"));
const sshKeysPath = "/disk/admin/.ssh/authorized_keys";
const modulesPath = adminPath + "_config_/_modules_.json";
const modulesDefaultPath = webPath + "assets/modulesdefault.json";
const aiPath = adminPath + "_config_/_ai_.json";
const certificatePath = adminPath + "letsencrypt/fullchain.pem";
const rootPath = "/var/log/";
let usersNb = 0;
let version = "";
let watcher: FSWatcher | null = null;
const sshTokens = new Map<string, number>();
const RESET = "/usr/local/modules/_core_/reset.sh";
// Never execSync a sudo: its PAM session runs pam.sh, whose websocat waits on this process (port 8094), a deadlock
const execFileAsync = promisify(execFile);

//Functions
export async function initCloud() {
	console.log("auth.ts: initCloud");
	let needSave = false;
	if (_core_.hardware === undefined)
		_core_.hardware = { model:"" };
	if (_core_?.hardware?.model == "") {
		// needSave only once the model is set: a model left empty would rewrite _core_.json at each call,
		// and betterauth and betterauth-studio, both watching it, would call each other forever
		try {
			if (existsSync("/dev/dongle_platform/model")) {
				_core_.hardware.model = readFileSync("/dev/dongle_platform/model", "utf-8").trimEnd();
				_core_.hardware.serial = readFileSync("/dev/dongle_platform/serial", "utf-8").trimEnd();
			} else {
				_core_.hardware.model = "Server";
				_core_.hardware.serial = (Math.random().toString(16).substring(2) + Math.random().toString(16).substring(2)).slice(0, 16);
			}
			const data = await fsSize();
			_core_.hardware.disk = data.find(d => d.mount === "/disk")?.fs;
			_core_.hardware.mem = Math.round(totalmem() / (1024 ** 3));
			needSave = true;
		} catch (e) {}
	}
	const ipLocal = getIPLocal();
	console.log("IP local: " + ipLocal);
	if (_core_.ipLocal !== ipLocal) {
		_core_.ipLocal = ipLocal;
		needSave = true;
		// The DNS filter listens on the LAN address: again on the new one
		if (_core_.dns === "adguardhome" || _core_.dns === "pihole")
			execFileAsync("sudo", [RESET, "-n", _core_.dns]).catch((e) => console.log("auth.ts: dns.sh failed: " + e.message));
	}
	const ipExtern = await getIPExtern();
	console.log("IP extern: " + ipExtern);
	if (_core_.ipExtern !== ipExtern) {
		_core_.ipExtern = ipExtern;
		needSave = true;
	}
	if (needSave) {
		if (watcher != null) {
			await watcher.close();
			watcher = null;
		}
		writeFileSync(corePath, JSON.stringify(_core_, null, "\t"), "utf-8");
	}
	if (watcher == null)
		watcher = watch(corePath, { persistent:true }).on("change", (path) => {
			// A change can come while the file is being written (empty or partial): keep the current value, the end of the write is another change
			try {
				_core_ = JSON.parse(readFileSync(corePath, "utf-8"));
			} catch(e) {
				console.log("auth.ts: " + corePath + " not readable yet");
				return;
			}
			initCloud();
		});
}

function start() {
	console.log("auth.ts: start");
	try {
		version = readFileSync((process.env.PRODUCTION === "true" ? "" : "../rootfs") + "/usr/local/modules/_core_/version.txt", "utf-8").trim();
	} catch(e) {}
	if (!existsSync(secretPath))
		writeFileSync(secretPath, randomBytes(32).toString("base64"), "utf-8");
	initCloud();
}

// Evaluated per request so changes to cloud (first boot, setup, IP change) apply without restart
function getTrustedOrigins(): string[] {
	if (process.env.PRODUCTION !== "true")
		return [ "http://localhost:8100" ];
	const origins = [ "*.maxi.cloud" ];
	const domain = _core_?.info?.domain;
	// A pattern without wildcard must be a full origin: a bare domain never matches
	if (typeof domain === "string" && domain.length > 0)
		origins.push("https://" + domain, "*." + domain);
	const ip = _core_.ipLocal;
	if (ip)
		origins.push("http://" + ip, "http://" + ip + ":*", "https://" + ip, "https://" + ip + ":*");
	return origins;
}

export async function getIPExtern() {
	try {
		// A local only cloud doesn't talk to maxi.cloud
		const ipify = "https://api.ipify.org?format=json";
		let response = await fetch(_core_?.info?.localOnly === true ? ipify : "https://maxi.cloud/master/ip.json");
		if (!response.ok && _core_?.info?.localOnly !== true)
			response = await fetch(ipify);
		if (response.ok) {
			const data = await response.json();
			return data["ip"];
		}
	} catch (error) {
		//console.error("Cannot get extern IP address", error);
	}
	return "";
}

// AI keys and routing live in their own file: _core_.json is sent to the browser in the session
function aiRead() {
	const ai = jsonRead(aiPath) ?? {};
	return { keys:ai.keys ?? {}, routing:ai.routing ?? {} };
}

function aiKeyMask(key: string) {
	return key.length > 8 ? "********" + key.slice(-4) : "********";
}

function getIPLocal() {
	const networkInterfaces_ = networkInterfaces();
	for (const name of Object.keys(networkInterfaces_)) {
		const addresses = networkInterfaces_[name];
		if (addresses)
			for (const address of addresses)
				if (address.family === "IPv4" && !address.internal)
					return address.address;
	}
	return "";
}

export async function jwkInit() {
	const response = await fetch("http://localhost:" + port + "/auth/jwks-pem");
	const fileContent = await response.text();
	writeFileSync(jwkPath, fileContent, "utf-8");
}

function findDomain(hostname) {
	const fqdn = hostname.replace(/^([^:]*)(?::\d+)?$/i, '$1');
	let domain;
	const parts = fqdn.split('.');
	if (parts.length <= 2 || !isNaN(Number(parts[parts.length - 1])))
		domain = fqdn;
	else {
		const sliceIndex = (parts[parts.length - 2] === "maxi") ? -3 : -2;
		domain = parts.slice(sliceIndex).join('.');
	}
	return domain;
}

function sendToApp(data) {
	communicationReceive(JSON.stringify(data), "auth");
}

function extraEndpoints(): BetterAuthPlugin {
	return {
		id: "endpointsID",
		endpoints: {
			status: createAuthEndpoint("/status", {
				method: "GET",
			}, async(ctx) => {
				console.log("Better Auth: version " + ctx.context.version);
				return Response.json({ status:"healthy", version, demo:statusDemo, timestamp:new Date().toISOString() }, { status:200 });
			}),

			settingsSave: createAuthEndpoint("/settings/save", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 })
				let ret = false;
				let dnsError = false;
				// sshKeys go to their own file, the other keys are merged into _core_.json security
				const { sshKeys, ...security } = ctx.body?.security ?? {};
				try {
					const cloud = JSON.parse(readFileSync(corePath, "utf-8"));
					// Scenario server: admin never has sudo rights
					if (typeof cloud.server === "string" && cloud.server != "")
						delete security.adminSudo;
					const groups = execSync("id -Gn").toString();
					if (typeof security.adminSudo === "boolean" && groups.split(" ").includes("sudo") != security.adminSudo)
						await execFileAsync("sudo", [RESET, "-s", security.adminSudo ? "1" : "0"]);
					const autoLoginOld = cloud.security?.autoLogin === true;
					const torrentOld = cloud.security?.includeTorrent !== false;
					cloud.security = { ...cloud.security, ...security };
					// reset.sh -t validates against timedatectl list-timezones and fails on unknown names
					const timezone = ctx.body?.timezone;
					if (typeof timezone === "string" && /^[A-Za-z0-9_+\-\/]+$/.test(timezone) && timezone !== cloud.hardware?.timezone) {
						await execFileAsync("sudo", [RESET, "-t", timezone]);
						cloud.hardware = { ...cloud.hardware, timezone };
					}
					// DNS filter on <LAN IP>:53 (dns.sh): saved only once applied
					const dns = ctx.body?.dns;
					if (["none", "adguardhome", "pihole"].includes(dns) && dns !== (cloud.dns ?? "none")) {
						try {
							await execFileAsync("sudo", [RESET, "-n", dns]);
							cloud.dns = dns;
						} catch (e) {
							// Not answering on port 53 (dns.sh output in the log): the other settings are still saved
							console.log("auth.ts: dns.sh " + dns + " failed: " + (e as any).stdout);
							dnsError = true;
						}
					}
					writeFileSync(corePath, JSON.stringify(cloud, null, "\t"), "utf-8");
					// AppALEnabled lives in the Apache2 configuration: regenerate it and reload Apache2, as refresh.sh does
					if ((cloud.security.autoLogin === true) != autoLoginOld || (cloud.security.includeTorrent !== false) != torrentOld)
						modulesInitA2o();
					ret = true;
				} catch (error) {}
				if (typeof sshKeys === "string" && sshKeys !== "")
					writeFileSync(sshKeysPath, sshKeys, "utf-8");
				return Response.json({ status:(ret ? "success" : "error"), dnsError }, { status:200 });
			}),

			settingsAIGet: createAuthEndpoint("/settings/ai", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				const ai = aiRead();
				// Keys never go back to the browser in clear, only masked
				const keys = {};
				for (const [id, key] of Object.entries<string>(ai.keys))
					keys[id] = aiKeyMask(key);
				return Response.json({ status:"success", keys, routing:ai.routing }, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			settingsAISave: createAuthEndpoint("/settings/ai-save", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				const old = aiRead();
				const modulesDefault = jsonRead(modulesDefaultPath) ?? {};
				const proxies = new Set(Object.values<any>(modulesDefault).flatMap(m => Array.isArray(m?.aiProxy) ? m.aiProxy : []));
				const ai = { keys:{}, routing:{} };
				for (const [id, key] of Object.entries<any>(ctx.body?.keys ?? {})) {
					// Keys end up in module configs written by shell scripts: no whitespace or quotes
					if (!proxies.has(id) || id == "mAxI" || typeof key !== "string" || key.length > 4096 || /[\s"'`$\\]/.test(key))
						continue;
					// The browser sends back the mask when the key was not changed
					const value = old.keys[id] !== undefined && key == aiKeyMask(old.keys[id]) ? old.keys[id] : key;
					if (value != "")
						ai.keys[id] = value;
				}
				for (const [name, id] of Object.entries<any>(ctx.body?.routing ?? {})) {
					const aiProxy = modulesDefault[name]?.aiProxy;
					if (Array.isArray(aiProxy) && aiProxy.includes(id) && (id == "mAxI" || ai.keys[id] !== undefined))
						ai.routing[name] = id;
				}
				try {
					writeFileSync(aiPath, JSON.stringify(ai, null, "\t"), { encoding:"utf-8", mode:0o600 });
					chmodSync(aiPath, 0o600);
				} catch (error) {
					return Response.json({ status:"error" }, { status:200 });
				}
				return Response.json({ status:"success" }, { status:200 });
			}),

			settingsWiFiGet: createAuthEndpoint("/settings/wifi", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				let device, ssid, pwd;
				const ret1 = execSync("nmcli -t -f NAME,DEVICE connection show | grep wlan0");
				[ssid, device] = ret1.toString().trim().split(":");
				pwd = execSync("nmcli -s -g 802-11-wireless-security.psk connection show \"" + ssid + "\"").toString();
				return Response.json({ device, ssid, pwd }, { status:200 });
			}),

			settingsWiFiApply: createAuthEndpoint("/settings/wifi-apply", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 })
				sendToApp({ a:"wifi", wifi:ctx.body?.wifi });
				return Response.json({ status:"success" }, { status:200 });
			}),

			settingsSshKeys: createAuthEndpoint("/settings/sshkeys", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return new Response("", { status:500 });
				return new Response(readFileSync(sshKeysPath, "utf8"), { status:200 });
			}),

			settingsCertificateInfo: createAuthEndpoint("/settings/certificate-info", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				try {
					const certData = readFileSync(certificatePath);
					const cert = new X509Certificate(certData);
					return Response.json({
						"status":"success",
						"date": cert.validToDate,
						"dateString": cert.validTo,
						"domains": cert.subjectAltName ? cert.subjectAltName.split(", ").map(d => d.replace(/^DNS:/, "")) : []
					}, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
				} catch(err) { return Response.json({ status:"error" }, { status:200 }); }
			}),

			settingsCertificateRenew: createAuthEndpoint("/settings/certificate-save", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				return Response.json({ "status":"success" }, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			hardware: createAuthEndpoint("/hardware", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				_core_.ipLocal = getIPLocal();
				_core_.ipExtern = await getIPExtern();
				return Response.json(_core_.hardware, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			refresh: createAuthEndpoint("/refresh", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				sendToApp({ a:"refresh-webserver" });
				return Response.json({ "status":"success" }, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			profileSave: createAuthEndpoint("/profile/save", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				ctx?.context.options.database.prepare("UPDATE user SET settings = ? WHERE id = ?").run(JSON.stringify(ctx.body), ctx.context.session.user.id);
				return Response.json({ "status":"success" }, { status:200 });
			}),

			settingsAiSave: createAuthEndpoint("/settings-ai/save", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				return Response.json({ "status":"success" }, { status:200 });
			}),

			stats: createAuthEndpoint("/stats", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				const ret = {};
				if (usersNb == 0) {
					const countStatement = ctx?.context.options.database.prepare("SELECT COUNT(*) AS count FROM user");
					const result = countStatement.get();
					usersNb = result?.count;
				}
				ret["users"] = { count: usersNb };
				const dataLoad = await currentLoad();
				ret["cpu"] = {
					current: {
						user: parseFloat(dataLoad.currentLoadUser.toFixed(2)), //%
						system: parseFloat(dataLoad.currentLoadSystem.toFixed(2)), //%
						usersystem: parseFloat((dataLoad.currentLoadUser + dataLoad.currentLoadSystem).toFixed(2)), //%
						idle: parseFloat(dataLoad.currentLoadIdle.toFixed(2)) //%
					},
					average: parseFloat(dataLoad.avgLoad.toFixed(2)) //%
				};
				const dataMem = await mem();
				ret["mem"] = {
					total: (dataMem.total / (1000 * 1000)).toFixed(0), //MB
					used: (dataMem.active / (1000 * 1000)).toFixed(0), //MB
					available: (dataMem.available / (1000 * 1000)).toFixed(0), //MB
					swap: {
						total: (dataMem.swaptotal / (1000 * 1000)).toFixed(0), //MB
						used: (dataMem.swapused / (1000 * 1000)).toFixed(0), //MB
						available: (dataMem.swapfree / (1000 * 1000)).toFixed(0) //MB
					}
				};
				const dataStorage_ = await fsSize();
				const dataStorage = dataStorage_.find(fs_ => fs_.mount === "/");
				if (dataStorage)
					ret["storage"] = {
						usage: parseFloat(dataStorage.use.toFixed(2)), //%
						size: parseFloat((dataStorage.size / (1000 * 1000)).toFixed(0)), //MB
						used: parseFloat((dataStorage.used / (1000 * 1000)).toFixed(0)), //MB
						available: parseFloat((dataStorage.available / (1000 * 1000)).toFixed(0)) //MB
					};
				const dataNetwork_ = await networkStats();
				let dataNetwork;
				dataNetwork = dataNetwork_.find(nw => nw.iface === "wlan0");
				if (!dataNetwork)
					dataNetwork = dataNetwork_.find(nw => nw.iface === "eth0");
				if (!dataNetwork)
					dataNetwork = dataNetwork_.find(nw => nw.iface === "wlo1");
				if (dataNetwork)
					ret["network"] = {
						total: {
							rx: dataNetwork.rx_bytes ?? 0, //B
							tx: dataNetwork.tx_bytes ?? 0 //B
						},
						current: {
							rx: dataNetwork.rx_sec ?? 0, //B
							tx: dataNetwork.tx_sec ?? 0, //B
						}
					};
				return Response.json(ret, { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			serverLog: createAuthEndpoint("/server-log", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({}, { status:200 });
				let path = ctx.body?.path;
				path = path.replace(/\/\/+/g, "/");
				while (path.includes("/../"))
					path = path.replace(/\/[^/]+\/\.\.\//g, "/");
				path = path.replace(/^\/\.\.\/|\/\.\.\/?$/, "");
				const fullPath = rootPath + path;
				const stats = statSync(fullPath);
				if (stats.isDirectory())
					return Response.json(folderAndChildren(fullPath), { status:200 });
				else
					return new Response(readFileSync(fullPath, "utf8"), { status:200 });
			}),

			modulesData: createAuthEndpoint("/modules/data", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				return new Response(readFileSync(modulesPath, "utf-8"), { status:200, headers:{ "Cache-Control":"no-store, no-cache, must-revalidate" } });
			}),

			modulesControls: createAuthEndpoint("/module/controls", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				let ret;
				try {
					const modules = JSON.parse(readFileSync(modulesPath, "utf-8"));
					Object.entries(ctx.body).forEach(([key, value]) => {
						if (!modules[key])
							modules[key] = {};
						if (value?.["enabled"] === false) {
							modules[key].enabled = false;
							delete modules[key].permissions;
						} else if (value?.["permissions"]) {
							delete modules[key].enabled;
							if (!modules[key])
								modules[key] = {};
							modules[key].permissions = value["permissions"];
						}
						// User choice for a hibernation or container module, read by modulesIdleWatch
						if (typeof value?.["noSuspend"] === "boolean")
							modules[key].noSuspend = value["noSuspend"];
					});
					writeFileSync(modulesPath, JSON.stringify(modules, null, "\t"), "utf-8");
					ret = { status:"success" };
				} catch (error) {
					ret = { status:"error" };
				}
				return Response.json(ret, { status:200 });
			}),

			modulesSetup2: createAuthEndpoint("/modules/setup2", {
				method: "GET",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				sendToApp({ a:"setup2" });
				return Response.json({ status:"success" }, { status:200 });
			}),

			moduleRefresh: createAuthEndpoint("/module/refresh", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				if (process.env.PRODUCTION === "true")
					ctx.body?.services?.forEach((value) => { execSync("systemctl restart " + value); });
				return Response.json({ status:"success" }, { status:200 });
			}),

			moduleReset: createAuthEndpoint("/module/reset", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				if (ctx.context.session?.user?.role != "admin")
					return Response.json({ status:"error" }, { status:200 });
				if (typeof ctx.body.module != "string" || !/^[0-9a-z]+$/.test(ctx.body.module))
					return Response.json({ status:"error" }, { status:200 });
				let ret = false;
				let output = "";
				// Every browser and the app learn that the module is being reset, not only the caller
				broadcast({ a:"status", module:ctx.body.module, state:"start" });
				try {
					output = (await execFileAsync("sudo", [RESET, "-d", ctx.body.module], { maxBuffer:64 * 1024 * 1024 })).stdout;
					ret = true;
				} catch (e) {
					output = (e as { stdout?: string }).stdout ?? "";
				}
				// finish is sent by the reset script itself, a failed script never sends it
				if (!ret)
					broadcast({ a:"status", module:ctx.body.module, state:"error" });
				return Response.json({ status:ret ? "success" : "error", log:output }, { status:200 });
			}),

			moduleConfig: createAuthEndpoint("/module/config", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				let ret;
				try {
					ret = JSON.parse(readFileSync(adminPath + "_config_/" + ctx.body?.module + ".json", "utf8"));
				} catch (e) {
					ret = { status:"error" };
				}
				return Response.json(ret, { status:200 });
			}),

			moduleStats: createAuthEndpoint("/module/stats", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				let ret = {};
				try {
					if (ctx.body?.all) {
						const files = readdirSync("/var/log/apache2/");
						const matchingFiles = files.filter(file => /^stats-.*\.json$/.test(file));
						for (const file of matchingFiles)
							ret[file.replace("stats-", "").replace(".json", "")] = JSON.parse(readFileSync("/var/log/apache2/" + file, "utf8"));
					} else
						ret = JSON.parse(readFileSync("/var/log/apache2/stats-" + ctx.body?.module + ".json", "utf8"));
				} catch (e) {
					ret = { status:"error" };
				}
				return Response.json(ret, { status:200 });
			}),

			jwksPem: createAuthEndpoint("/jwks-pem", {
				method: "GET",
			}, async(ctx) => {
				const jwksRes = await fetch("http://localhost:" + port + "/auth/jwks");
				const jwks = await jwksRes.json();
				const key = await importJWK(jwks.keys[0], "ES256") as KeyObject;
				const pem = await exportSPKI(key);
				return new Response(pem, { status:200 });
			}),

			// One-time password for webssh2, wetty and cockpit: /access gets it, sshd or cockpit-session checks it through pam_app.so
			sshToken: createAuthEndpoint("/ssh/token", {
				method: "POST",
				use: [sensitiveSessionMiddleware]
			}, async(ctx) => {
				const user = ctx.context.session?.user;
				if (user?.role != "admin" || user?.["username"] != _core_.info.name)
					return Response.json({ status:"error" }, { status:200 });
				const now = Date.now();
				for (const [token, exp] of sshTokens)
					if (exp < now)
						sshTokens.delete(token);
				const token = "_ssh_" + randomBytes(32).toString("hex");
				sshTokens.set(token, now + 60000);
				return Response.json({ status:"success", token }, { status:200 });
			}),

			sshVerify: createAuthEndpoint("/ssh/verify", {
				method: "POST"
			}, async(ctx) => {
				// Only pam_app.so calls it on localhost:8091; through Apache, X-Forwarded-For is always set
				if (ctx.request?.headers?.get("x-forwarded-for"))
					return Response.json({ status:"error" }, { status:200 });
				const token = String(ctx.body?.token ?? "");
				const exp = sshTokens.get(token);
				sshTokens.delete(token);
				return Response.json({ status:(exp !== undefined && exp > Date.now() ? "success" : "error") }, { status:200 });
			})
		}
	}
}

//Run
start();

export const auth = betterAuth({
	secret: readFileSync(secretPath, "utf-8").trim(),
	baseURL: "http://localhost:" + port + "/auth",
	trustedOrigins: async () => getTrustedOrigins(),
	database: new Database(databasePath),
	emailAndPassword: { enabled:true, autoSignIn:false },
	advanced: { disableOriginCheck: process.env.PRODUCTION !== "true", disableCSRFCheck: process.env.PRODUCTION !== "true" },
	user: {
		deleteUser: {
			enabled: true,
			beforeDelete: async (user, request) => {
				if (user["username"] == _core_.info.name)
					throw new APIError("BAD_REQUEST", { message:"First account (username is the cloud name) can't be deleted" });
			}
		},
		additionalFields: {
			approved: {
				type: "boolean",
				required: true,
				defaultValue: false,
				input: false
			},
			settings: {
				type: "string",
				required: true,
				defaultValue: JSON.stringify({ lang:"en", powerUser:false, tags:[], dontShowAgain:[], welcomeTourShown:false }),
			}
		}
	},
	plugins: [
		username(),
		customSession(async ({ user, session }) => {
			return { _core_:{ hardware:_core_.hardware, info:_core_.info, security:_core_.security, ipLocal:_core_.ipLocal, ipExtern:_core_.ipExtern, dns:_core_.dns ?? "none" }, session, user };
		}),
		emailOTP({
			async sendVerificationOTP({ email, otp, type }) {
				sendToApp({ a:"passcode", v:parseInt(otp) });
				if (type === "email-verification") {
					sendVerificationEmail(email, otp);
				} else if (type === "sign-in") {
					sendSignInOTP(email, otp);
				} else if (type === "forget-password") {
					sendPasswordResetVerificationEmail(email, otp);
				}
			},
		}),
		magicLink({
			async sendMagicLink({ email, token, url }) {
				await sendMagicLinkEmail(email, token, url);
			},
		}),
		twoFactor({
			skipVerificationOnEnable:true,
			otpOptions: {
				async sendOTP({ user, otp }, request) {
					sendToApp({ a:"otp", v:parseInt(otp), e:user?.["email"] });
					sendSignInOTP(user?.["email"], otp);
				}
			}
		}),
		//haveIBeenPwned({ customPasswordCompromisedMessage:"Please choose a more secure password." }),
		admin(),
		jwt({
			jwt: {
				expirationTime: "1w",
				definePayload: ({ user }) => {
					return {
						role: user["role"],
						username: user["username"],
						cloudname: _core_.info?.name,
						user
					};
				}
			},
			jwks: { keyPairConfig:{ alg:"ES256" } }
		}),
		extraEndpoints()
	],
	hooks: {
		before: createAuthMiddleware(async (ctx) => {
			if (_core_?.security?.newUserNeedsApproval === true && (ctx.path == "/sign-in/email" || ctx.path == "/sign-in/username")) {
				const identifier = ctx.body?.email || ctx.body?.username;
				console.log("Attempting login for: " + identifier);
				const userDb = await ctx.context.adapter.findOne({
					model: "user",
					where: [ { field:ctx.path === "/sign-in/email" ? "email" : "username", value:identifier } ]
				});
				if (userDb && !userDb["approved"]) {
					console.log(identifier + " is pending admin approval.");
					throw new APIError("UNAUTHORIZED", { message: "Your account is pending admin approval." });
				}
			}
			if (ctx.path == "/admin/update-user") {
				const userDb = await ctx.context.adapter.findOne({
					model: "user",
					where: [ { field:"id", value:ctx.body?.userId } ]
				});
				if (userDb && userDb?.["username"] == _core_.info.name)
					throw new APIError("UNAUTHORIZED", { message: "Can't change super admin." });
			}
		}),
		after: createAuthMiddleware(async (ctx) => {
/*
			console.log("###########################");
			const responseBody = ctx.context.returned;
			let logBody;
			if (responseBody instanceof Response) {
				const status = responseBody.status || 200;
				const bodyText = await responseBody.text();
				logBody = bodyText.startsWith("{") || bodyText.startsWith("[") ? JSON.stringify(JSON.parse(bodyText), null, 2) : bodyText;
				console.log(`${status} for ${ctx.method} ${ctx.path}:\n`, logBody);
			} else {
				logBody = typeof responseBody === "string" ? responseBody : JSON.stringify(responseBody, null, 2);
				console.log(`200 for ${ctx.method} ${ctx.path}:\n`, logBody);
			}
			console.log("###########################");
*/
			// A failed call returns an APIError, which carries a statusCode
			const failed = ctx.context.returned?.["statusCode"] !== undefined;
			// A TOTP sign-in also clears the OTP still shown on the dongle screen
			if ((ctx.path == "/two-factor/verify-otp" || ctx.path == "/two-factor/verify-totp") && !failed)
				sendToApp({ a:"otp", v:0 });
			if (!failed && (ctx.path == "/sign-in/email" || ctx.path == "/sign-in/username" || ctx.path == "/two-factor/verify-otp" || ctx.path == "/two-factor/verify-totp")) {
				// A sign-in waiting for 2FA (twoFactorRedirect) has no user yet: notify after the verify
				const user = ctx.context.returned?.["user"];
				if (user && statusDemo)
					console.log("Sign-in for " + user.email + ", " + user.username);
				else if (user && _core_?.security?.signInNotification === true && user.email)
					sendSignInNotification(user.email).catch((e) => console.error("auth.ts: sendSignInNotification " + e.message));
			}
			// Every better-auth cookie gets the cloud Domain, on every path (2FA enable/disable, sign-out...):
			// a host-only copy next to the domain one leaves two session_token cookies and a stale one wins
			// two_factor stays host-only: the twoFactor plugin sets it after this hook on sign-in
			const headers = ctx?.context?.responseHeaders;
			const cookies = headers?.getSetCookie() || [];
			const needsDomain = (c) => c.startsWith("better-auth.") && !c.startsWith("better-auth.two_factor=") && !/;\s*domain=/i.test(c);
			if (cookies.some(needsDomain)) {
				const domain = findDomain(ctx.request?.headers?.get("host") || "");
				headers.delete("set-cookie");
				for (const c of cookies)
					headers.append("set-cookie", needsDomain(c) ? c + "; Domain=" + domain : c);
			}
			if (ctx.path == "/token" && ctx.context.returned?.["token"]) {
				const domain = findDomain(ctx.request?.headers?.get("host") || "");
				ctx.setCookie("jwt", ctx.context.returned["token"], {
					httpOnly: true,
					domain,
					path: "/"
				});
				ctx.context.returned["token"] = "";
			}
			if (ctx.path == "/revoke-session") {
				if (statusDemo)
					console.log("Sign-out");
				else {
					const domain = findDomain(ctx.request?.headers?.get("host") || "");
					ctx.setCookie("jwt", "", { httpOnly: true, domain, path: "/", expires: new Date(0), maxAge: 0 });
				}
			}
			if (ctx.path == "/sign-up/email") {
				if (statusDemo)
					console.log("Sign-up for " + ctx.context.returned?.["user"]?.email + ", " + ctx.context.returned?.["user"]?.username);
				else {
					if (_core_?.security?.signInNotification === true && ctx.context.returned?.["user"]?.email !== "")
						sendSignInNotification(ctx.context.returned?.["user"]?.email).catch((e) => console.error("auth.ts: sendSignInNotification " + e.message));
				}
			}
		})
	},
	databaseHooks: {
		user: {
			create: {
				before: async (user, ctx) => {
					const countStatement = ctx?.context.options.database.prepare("SELECT COUNT(*) AS count FROM user");
					const result = countStatement.get();
					if (result?.count == 0) {
						const cloudF = JSON.parse(readFileSync(corePath, "utf-8"));
						if (Object.keys(cloudF).length === 0) {
							console.log("PROBLEM: Creating first user but _core_.json is empty");
						}
						user.username = cloudF.info.name;
						user.approved = true;
						user.role = "admin";
						// Since 1.7, a magic link or email OTP sign-in of an unverified account deletes its password and sessions
						user.emailVerified = true;
					} else {
						if (user.username === undefined)
							user.username = "user-" + Math.floor(Math.random() * 99999);
					}
					return { data: { ...user } };
				}
			}
		}
	}
});
