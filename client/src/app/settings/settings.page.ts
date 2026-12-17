import { Component, ViewChild, ElementRef, ChangeDetectorRef, HostListener } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Subscription } from 'rxjs';
import { Global } from '../env';

declare var appConnectToggle: any;
declare var appLanguage: any;
declare var appSend: any;

@Component({
	selector: 'app-settings',
	templateUrl: './settings.page.html',
	standalone: false
})

export class Settings {
L(st) { return this.global.mytranslate(st); }
tabs = [
	{ id:"general", label:"General", icon:"options-outline" },
	{ id:"domains", label:"Domains", icon:"globe-outline" },
	{ id:"connectivity", label:"Connectivity", icon:"wifi-outline" },
	{ id:"vpn", label:"VPN", icon:"lock-closed-outline" },
	{ id:"security", label:"Security", icon:"shield-outline" }
];
activeTab = "general";
adminSudo: boolean;
autoLogin: boolean;
newUserNeedsApproval: boolean;
signInNotification: boolean;
torrentDisable: boolean;
// System language: hardware screen (app), _core_.info.language
systemLanguage = "en";
sshKeys = "";
// sshKeys is only saved once loaded, an empty value removes all the keys
sshKeysLoaded = false;
// Wi-Fi through the websocket (scan) and settings/wifi*, null while loading
wifi: { device:boolean, ssid:string, strength:number } = null;
wifiSsid = "";
wifiPassword = "";
wifiPasswordShow = false;
wifiScanning = false;
wifiApplying = false;
ssids: { ssid:string, strength:number }[] = null;
@ViewChild("wifiSsidE") wifiSsidE: ElementRef;
// VPN client (vpn.sh): applied on its own, not by save(); null while loading
vpn: { enabled:boolean, routing:string, type:string, server:string, username:string, address:string, addressExtern:string, country:string, countryVpn:string } = null;
vpnConf = "";
vpnUsername = "";
vpnPassword = "";
vpnEnabled = false;
vpnRouting = "torrent";
dVpn = true;
vpnBusy = false;
private vpnTimer: any;
// Torrent IP test: "", adding, waiting, timeout, error (vpnTorrentError) or the IP address seen by the tracker
vpnTorrent = "";
vpnTorrentError = "";
private vpnTorrentTimer: any;
eventSub: Subscription;
refreshSub: Subscription;
// DNS filter on port 53 of the LAN address (dns.sh): none, adguardhome or pihole
dnsModule = "none";
dSave: boolean = true;
externalIP = "";
currentTime: string = "";
selectedTimezone: string = "America/Los_Angeles";
timezones: { value: string, label: string }[] = [];
timezoneZones: { timezone: string, country: string, points: string }[] = [];
timezoneHover = "";
// Legacy names used by the timezone-picker map data that timedatectl (reset.sh -t) does not list
private static timezoneAliases = {
	"America/Godthab": "America/Nuuk",
	"Asia/Calcutta": "Asia/Kolkata",
	"Asia/Choibalsan": "Asia/Ulaanbaatar",
	"Asia/Rangoon": "Asia/Yangon",
	"Europe/Kiev": "Europe/Kyiv",
	"Europe/Uzhgorod": "Europe/Kyiv",
	"Europe/Zaporozhye": "Europe/Kyiv",
	"Pacific/Enderbury": "Pacific/Kanton"
};
private timer: any;
certificateExpirationDate;
certificateDomains;

constructor(public global: Global, private cdr: ChangeDetectorRef, private httpClient: HttpClient) {
	this.refreshSub = global.refreshUI.subscribe(event => {
		this.cdr.detectChanges();
	});
	this.eventSub = global.communicationEvent.subscribe(event => {
		if (event.msg == "communication")
			this.communicationReceive(event.data);
	});
	// Not started by default any more: system language and Wi-Fi scan go through it
	if (this.global.connectedWS == 0)
		appConnectToggle(true);
	this.securityLoad();
	this.dSave = true;
	this.global.getExternalIP().then((ip) => {
		this.externalIP = ip;
		const ipv4Regex = /^(?:(?:25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\.){3}(?:25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])$/;
		if (!this.global.developer && !ipv4Regex.test(window.location.hostname) && !this.global.demo && this.externalIP == this.global.session?._core_?.ipExtern && this.global.session?._core_?.ipLocal != "")
			this.global.presentToast("You seem to be on the same network as the " + global.session?._core_?.hardware?.model + ". You can have direct access through <a href='http://" + this.global.session?._core_?.ipLocal + "' class='underline' target='_blank'>http://" + this.global.session?._core_?.ipLocal + "</a>", "info", { timeOut:10000, enableHtml:true });
	});
	this.updateTime();
	this.timer = setInterval(() => { this.updateTime(); }, 1000);
	this.certificateGetInfo();
	this.timezonesLoad();
}

ngAfterViewInit() {
	if (this.global.session?._core_?.hardware?.disk?.startsWith("/dev/mmcblk"))
		this.global.presentToast(this.L("It seems that you are using a micro SD card. This OS requires a high performance disk, so we recommend to use a NVMe SSD."), "warning", { timeOut:0 });
	if (this.global.session?._core_?.hardware?.mem < 8)
		this.global.presentToast(this.L("This OS requires at least 8GB of RAM."), "warning", { timeOut:0 });
}

ngOnDestroy() {
	clearInterval(this.timer);
	clearTimeout(this.vpnTimer);
	clearTimeout(this.vpnTorrentTimer);
	this.eventSub.unsubscribe();
	this.refreshSub.unsubscribe();
	// Keep the socket while a first-time setup or a module reset still reports its status
	if (this.global.setupUIProgress == 0 && !this.global.resetUIModules.length)
		appConnectToggle(false);
}

@HostListener("document:keydown", ["$event"]) handleKeyboardEvent(event: KeyboardEvent) {
	const i = this.tabs.findIndex(tab => tab.id == this.activeTab);
	if (event.ctrlKey && (event.key == '~' || (event.shiftKey && event.keyCode == 192) || event.keyCode == 37 || event.keyCode == 40))
		this.tabSet(this.tabs[(i - 1 + this.tabs.length) % this.tabs.length].id);
	else if (event.ctrlKey && (event.key == '`' || event.keyCode == 192 || event.keyCode == 38 || event.keyCode == 39))
		this.tabSet(this.tabs[(i + 1) % this.tabs.length].id);
}

// Data of a tab loaded when it is first shown
tabSet(id: string) {
	this.activeTab = id;
	if (id == "connectivity" && this.wifi == null)
		this.wifiGet();
	else if (id == "vpn" && this.vpn == null)
		this.vpnGet(true);
	else if (id == "security" && !this.sshKeysLoaded)
		this.sshKeysGet();
}

communicationReceive(data) {
	if (data.ssids) {
		this.ssids = data.ssids.filter((net, i) => data.ssids.findIndex(n => n.ssid == net.ssid) == i);
		this.wifiScanning = false;
	} else if (data.a == "wifi-status") {
		this.wifiApplying = false;
		if (data.ok)
			this.global.presentToast(this.L("Connected to the Wi-Fi network") + " " + data.ssid, "success");
		else
			this.global.presentToast(this.L("Could not connect to the Wi-Fi network") + " " + data.ssid, "error");
		this.wifiGet();
	}
	this.cdr.detectChanges();
}

securityLoad() {
	const security = this.global.session?._core_?.security ?? {};
	this.adminSudo = security.adminSudo === true;
	this.autoLogin = security.autoLogin === true;
	this.newUserNeedsApproval = security.newUserNeedsApproval === true;
	this.signInNotification = security.signInNotification === true;
	this.torrentDisable = security.includeTorrent === false;
	this.selectedTimezone = this.global.session?._core_?.hardware?.timezone || "America/Los_Angeles";
	this.dnsModule = this.global.session?._core_?.dns ?? "none";
	const language = this.global.session?._core_?.info?.language;
	this.systemLanguage = this.global.languages.some(lang => lang.code == language) ? language : "en";
}

domainUrl(name: string) {
	return name ? "https://" + name + ".maxi.cloud" : "";
}

// Shown at once on the hardware screen, kept in _core_.json by save()
languageChange() {
	this.dSave = false;
	appLanguage(this.systemLanguage);
}

// An enabled module can be the DNS filter (the current one stays selectable)
dnsAvailable(module: string) {
	return module == this.dnsModule || this.global.modulesData.some(m => m.module == module && m.enabled !== false);
}

async save() {
	const security = { adminSudo:this.adminSudo, autoLogin:this.autoLogin, newUserNeedsApproval:this.newUserNeedsApproval, signInNotification:this.signInNotification, includeTorrent:!this.torrentDisable };
	const data = { security:{ ...security, ...(this.sshKeysLoaded ? { sshKeys:this.sshKeys } : {}) }, timezone:this.selectedTimezone, dns:this.dnsModule, language:this.systemLanguage };
	const ret = await this.httpClient.post("/_app_/auth/settings/save", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.global.consolelog(2, "Auth settings/save: ", ret);
	if (ret?.["sshKeysError"] === true) {
		this.global.presentToast(this.L("Invalid SSH public key: one key per line, like ssh-ed25519 AAAA... comment"), "error");
		return;
	}
	if (ret?.["status"] !== "success") {
		this.global.presentToast(this.L("Settings could not be saved."), "error");
		return;
	}
	if (ret?.["dnsError"] === true) {
		this.global.presentToast(this.L("The DNS filter doesn't answer on port 53: previous choice kept."), "error");
		this.dnsModule = this.global.session?._core_?.dns ?? "none";
	} else if (this.global.session?._core_)
		this.global.session._core_.dns = this.dnsModule;
	// Keep the session in sync so the page shows the saved values when it is opened again
	if (this.global.session?._core_)
		this.global.session._core_.security = { ...this.global.session._core_.security, ...security };
	if (this.global.session?._core_?.hardware)
		this.global.session._core_.hardware.timezone = this.selectedTimezone;
	if (this.global.session?._core_?.info)
		this.global.session._core_.info.language = this.systemLanguage;
	this.global.modulesDataPrepare();
	this.global.presentToast(this.L("Settings saved."), "success");
	this.dSave = true;
}

async refresh() {
	const ret = await this.httpClient.get("/_app_/auth/refresh-apache2", {headers:{"content-type": "application/json"}}).toPromise();
	this.global.consolelog(2, "Auth Refresh: ", ret);
	this.global.presentToast("Modules have been refreshed.", "success");
	this.global.modulesDataPrepare();
}

async wifiGet() {
	try {
		const ret = await this.httpClient.get("/_app_/auth/settings/wifi", { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/wifi: ", ret);
		this.wifi = ret?.["status"] == "success" ? { device:ret["device"], ssid:ret["ssid"], strength:ret["strength"] } : { device:false, ssid:"", strength:0 };
		if (this.wifiSsid == "")
			this.wifiSsid = this.wifi.ssid;
	} catch (e) {
		this.wifi = { device:false, ssid:"", strength:0 };
	}
	this.cdr.detectChanges();
}

// The result comes back on the websocket as {ssids}
wifiScan() {
	if (this.global.connectedWS != 2) {
		this.global.presentToast(this.L("Not connected to the system, please try again in a few seconds."), "warning");
		appConnectToggle(true);
		return;
	}
	this.wifiScanning = true;
	appSend({ a:"wifi-scan" });
	// nmcli can take a while to rescan, never keep the button disabled for good
	setTimeout(() => { this.wifiScanning = false; this.cdr.detectChanges(); }, 15000);
}

wifiSelect(ssid: string) {
	this.wifiSsid = ssid;
	this.wifiSsidE?.nativeElement.focus();
}

// The result comes back on the websocket as {a:"wifi-status"}
async wifiApply() {
	if (!await this.global.presentQuestion("Wi-Fi", this.L("Change the Wi-Fi network?"), this.L("The system may be unreachable for a minute. If you are connected through this Wi-Fi, reload the page once your device is on the new network.")))
		return;
	this.wifiApplying = true;
	try {
		const ret = await this.httpClient.post("/_app_/auth/settings/wifi-apply", JSON.stringify({ ssid:this.wifiSsid, password:this.wifiPassword }), { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/wifi-apply: ", ret);
		if (ret?.["status"] != "success") {
			this.wifiApplying = false;
			this.global.presentToast(this.L("Invalid Wi-Fi SSID or password."), "error");
		} else
			this.global.presentToast(this.L("Connecting to the Wi-Fi network..."), "info");
	} catch (e) {
		this.wifiApplying = false;
	}
	this.wifiPassword = "";
	this.cdr.detectChanges();
}

// form: also reset the fields from the saved values
async vpnGet(form: boolean) {
	try {
		const ret = await this.httpClient.get("/_app_/auth/settings/vpn", { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/vpn: ", ret);
		if (ret?.["status"] == "success") {
			this.vpn = ret as any;
			if (form) {
				this.vpnEnabled = this.vpn.enabled;
				this.vpnRouting = this.vpn.routing;
				this.dVpn = true;
			}
		}
	} catch (e) {}
	this.cdr.detectChanges();
}

vpnFile(event) {
	const file: File = event.target.files?.[0];
	if (!file)
		return;
	if (file.size > 65536) {
		this.global.presentToast(this.L("File too large."), "error");
		return;
	}
	file.text().then(text => {
		this.vpnConf = text;
		this.dVpn = false;
		this.cdr.detectChanges();
	});
	event.target.value = "";
}

async vpnSave() {
	this.vpnBusy = true;
	const data = { enabled:this.vpnEnabled, routing:this.vpnRouting, conf:this.vpnConf, username:this.vpnUsername, password:this.vpnPassword };
	try {
		const ret = await this.httpClient.post("/_app_/auth/settings/vpn-save", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/vpn-save: ", ret);
		if (ret?.["status"] == "success") {
			this.vpnConf = this.vpnUsername = this.vpnPassword = "";
			this.dVpn = true;
			this.global.presentToast(this.L(this.vpnEnabled ? "VPN client applied, connecting..." : "VPN client disabled."), "success");
			this.vpnPoll(10);
		} else
			this.global.presentToast(this.L("The VPN client could not be applied.") + (ret?.["message"] ? " " + ret["message"] : ""), "error");
	} catch (e) {
		this.global.presentToast(this.L("The VPN client could not be applied."), "error");
	}
	this.vpnBusy = false;
	await this.vpnGet(false);
}

// The tunnel connects after vpn-save returns: status again every 2 s until connected
vpnPoll(count: number) {
	clearTimeout(this.vpnTimer);
	if (count <= 0)
		return;
	this.vpnTimer = setTimeout(async () => {
		await this.vpnGet(false);
		if (this.vpn?.enabled && !this.vpn.address)
			this.vpnPoll(count - 1);
	}, 2000);
}

// qBittorrent opened at once (a window opened after an await is blocked), the test torrent is added by better-auth
async vpnTorrentTest() {
	const qb = this.global.modulesData.find(m => m.module == "qbittorrent");
	if (qb?.link)
		window.open(qb.link, "_blank", "noopener");
	this.vpnTorrent = "adding";
	clearTimeout(this.vpnTorrentTimer);
	try {
		const ret = await this.httpClient.post("/_app_/auth/settings/vpn-torrent-test", "{}", { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/vpn-torrent-test: ", ret);
		if (ret?.["status"] != "success") {
			// Inline: the toast goes unseen behind the qBittorrent tab
			this.vpnTorrent = "error";
			this.vpnTorrentError = ret?.["message"] ?? "";
		} else {
			this.vpnTorrent = "waiting";
			this.vpnTorrentPoll(ret["token"], ret["hash"], 40);
		}
	} catch (e) {
		this.vpnTorrent = "error";
		this.vpnTorrentError = "";
	}
	this.cdr.detectChanges();
}

// Every 3 s for 2 min: qBittorrent announces to the tracker within seconds once the magnet is added
vpnTorrentPoll(token: string, hash: string, count: number) {
	this.vpnTorrentTimer = setTimeout(async () => {
		try {
			const ret = await this.httpClient.get("/_app_/auth/settings/vpn-torrent-status", { params:{ token, hash } }).toPromise();
			if (ret?.["ip"]) {
				this.vpnTorrent = ret["ip"];
				this.cdr.detectChanges();
				return;
			}
		} catch (e) {}
		if (count > 1)
			this.vpnTorrentPoll(token, hash, count - 1);
		else {
			this.vpnTorrent = "timeout";
			this.cdr.detectChanges();
		}
	}, 3000);
}

async sshKeysGet() {
	try {
		this.sshKeys = await this.httpClient.get("/_app_/auth/settings/sshkeys", { responseType:"text" }).toPromise();
		this.sshKeysLoaded = true;
	} catch (e) {
		this.global.presentToast(this.L("SSH keys could not be loaded."), "error");
	}
	this.cdr.detectChanges();
}

async certificateGetInfo() {
	try {
		const ret = await this.httpClient.get( "/_app_/auth/settings/certificate-info", {headers:{"content-type": "application/json"}}).toPromise();
		this.global.consolelog(2, "Auth settings/certificate-info: ", ret);
		this.certificateExpirationDate = ret["dateString"];
		this.certificateDomains = ret["domains"].filter(domain => !domain.startsWith("*")).join(", ");
	} catch(e) {}
}

async certificateRenew() {
}

updateTime() {
	const now = new Date();
	this.currentTime = now.toLocaleString("en-US", {
		timeZone: this.selectedTimezone,
		hour: '2-digit',
		minute: '2-digit',
		second: '2-digit',
		hour12: false
	});
}

onTimezoneChange() {
	this.dSave = false;
	this.updateTime();
}

timezoneClick(timezone: string) {
	this.selectedTimezone = timezone;
	this.onTimezoneChange();
}

// World map polygons from timezones.json, copied from timezone-picker 2.0.0-1 (MIT, Keval Bhatt,
// https://github.com/kevalbhatt/timezone-picker), loaded as a lazy chunk
async timezonesLoad() {
	const data: any = await import("./timezones.json");
	this.timezoneZones = (data.default ?? data).map(zone => ({ timezone: Settings.timezoneAliases[zone.timezone] ?? zone.timezone, country: zone.country, points: zone.points }));
	// Select options are the map timezones plus UTC, sorted by current offset (Intl handles daylight saving)
	const names = [...new Set(["UTC", ...this.timezoneZones.map(zone => zone.timezone)])];
	if (!names.includes(this.selectedTimezone))
		names.push(this.selectedTimezone);
	const now = new Date();
	this.timezones = names.map(name => ({ name, offset: this.timezoneOffset(name, now) }))
		.sort((a, b) => (a.offset ?? 0) - (b.offset ?? 0) || a.name.localeCompare(b.name))
		.map(tz => ({ value: tz.name, label: (tz.offset == null ? "" : this.timezoneOffsetLabel(tz.offset) + " ") + "(" + tz.name.replace(/_/g, " ") + ")" }));
	this.cdr.detectChanges();
}

// Offset in minutes, or null when the browser does not know the timezone
timezoneOffset(timezone: string, date: Date): number {
	try {
		const name = new Intl.DateTimeFormat("en-US", { timeZone: timezone, timeZoneName: "longOffset" }).formatToParts(date).find(part => part.type == "timeZoneName")?.value ?? "";
		const match = name.match(/^GMT([+-])(\d{2}):(\d{2})$/);
		if (!match)
			return 0;
		return (match[1] == "-" ? -1 : 1) * (parseInt(match[2]) * 60 + parseInt(match[3]));
	} catch (e) {
		return null;
	}
}

timezoneOffsetLabel(offset: number) {
	const abs = Math.abs(offset);
	return "GMT " + (offset < 0 ? "-" : "+") + String(Math.floor(abs / 60)).padStart(2, "0") + ":" + String(abs % 60).padStart(2, "0");
}

timezoneHoverSet(timezone: string) {
	const offset = this.timezoneOffset(timezone, new Date());
	this.timezoneHover = timezone.replace(/_/g, " ") + (offset == null ? "" : " (" + this.timezoneOffsetLabel(offset) + ")");
}

}
