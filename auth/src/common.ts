import "dotenv/config";
import { existsSync, readFileSync, writeFileSync } from "fs";
import { networkInterfaces } from "os";

//Variables
const production = process.env.PRODUCTION === "true";
export const adminPath = (production ? "" : "../rootfs") + "/disk/admin/modules/";
export const frpPath = (production ? "" : "../rootfs") + "/usr/local/modules/frp/";
export const webPath = production ? "/usr/local/modules/_core_/web/" : "../client/src/";
export const appSocketPath = adminPath + "betterauth/app.sock";

//Functions
// Every LAN IPv4 of the board (ethernet, Wi-Fi), not the 169.254.0.1 of the VM taps
export function localIPs(): string[] {
	const ips: string[] = [];
	for (const addresses of Object.values(networkInterfaces()))
		for (const address of addresses ?? [])
			if (address.family === "IPv4" && !address.internal && !address.address.startsWith("169.254.") && !ips.includes(address.address))
				ips.push(address.address);
	return ips;
}

export function jsonRead(path: string) {
	try {
		return JSON.parse(readFileSync(path, "utf-8"));
	} catch (e) {
		return null;
	}
}

export function jsonWrite(el, path: string) {
	try {
		writeFileSync(path, JSON.stringify(el, null, "\t"), "utf-8");
	} catch (e) {
		console.error("jsonWrite: " + path, e);
	}
}

// Equivalent of cJSON_HasObjectItem
export function has(o, key: string): boolean {
	return o !== null && typeof o === "object" && Object.prototype.hasOwnProperty.call(o, key);
}

// Equivalent of (int)cJSON_GetNumberValue
export function num(v): number {
	return typeof v === "number" ? Math.trunc(v) : 0;
}

// Equivalent of cJSON_ArrayForEach: works on arrays and objects
export function children(el): any[] {
	if (Array.isArray(el))
		return el;
	return el !== null && typeof el === "object" ? Object.values(el) : [];
}

export function tab(n: number): string {
	return n == 2 ? "\t\t" : n == 1 ? "\t" : "";
}

// Equivalent of jsonPrintArray from app/json.c
export function printArray(tabN: number, before0: string, before1: string, sub: string, el, after: string): string {
	return children(el).map((s, i) => tab(tabN) + (i == 0 ? before0 : before1) + sub + (sub.length == 0 ? "" : ".") + s + after).join("");
}

// Scenario server: this OS is itself the _os_ container (server_run on Firecracker, agent socket on gVisor). Its module
// containers then run on the host, each with its IP 10.<cloudID / 256>.<cloudID % 256>.<container.id>. Scenario hardware:
// a module container is a gVisor sandbox on the network of the host, reached on 127.0.0.1 as a native module
export function osContainerized(): boolean {
	return existsSync("/run/maxi-agent.sock") || /\bserver_run\b/.test(readFileSync("/proc/cmdline", "utf8"));
}

// Something to stop or suspend when idle: services or a container, without suspendNever (always running)
export function suspendable(elModule): boolean {
	return elModule?.suspendNever !== true && (has(elModule, "container") || children(elModule?.services).length > 0);
}

// The modules set up before it and running while it runs
export function dependencies(elModule): string[] {
	return children(elModule?.dependencies).filter((d) => typeof d === "string");
}

// Its dependencies and theirs, deepest first (the start order), each once; a cycle is cut
export function suspendClosure(modulesDefault, name: string): string[] {
	const out: string[] = [];
	const visit = (n: string, path: string[]) => {
		for (const dep of dependencies(modulesDefault[n])) {
			if (path.includes(dep) || !has(modulesDefault, dep))
				continue;
			visit(dep, [...path, dep]);
			if (!out.includes(dep))
				out.push(dep);
		}
	};
	visit(name, [name]);
	return out;
}
