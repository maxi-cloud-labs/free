import { Component, ViewChild, ChangeDetectorRef, HostListener } from '@angular/core';
import { Global } from '../env';
import { HttpClient } from '@angular/common/http';

@Component({
	selector: 'app-settings',
	templateUrl: './settings.page.html',
	standalone: false
})

export class Settings {
L(st) { return this.global.mytranslate(st); }
tabs = ["general", "domains", "connectivity", "vpn", "security"];
activeTab = this.tabs[0];
adminSudo: boolean;
autoLogin: boolean;
newUserNeedsApproval: boolean;
signInNotification: boolean;
torrentDisable: boolean;
sshKeys = "";
dSshKeys = true;
// Wi-Fi and VPN controls are not wired to the backend yet
wifiSsid = "";
wifiPassword = "";
vpnEnable = false;
// DNS filter on port 53 of the LAN address (dns.sh): none, adguardhome or pihole
dnsModule = "none";
dSave: boolean = true;
dWiFi: boolean = true;
externalIP = "";
currentTime: string = "";
selectedTimezone: string = "America/Los_Angeles";
timezones: { value: string, label: string }[] = [];
timezoneZones: { timezone: string, points: string }[] = [];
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
	global.refreshUI.subscribe(event => {
		this.cdr.detectChanges();
	});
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

@HostListener("document:keydown", ["$event"]) handleKeyboardEvent(event: KeyboardEvent) {
	if (event.ctrlKey && (event.key == '~' || (event.shiftKey && event.keyCode == 192) || event.keyCode == 37 || event.keyCode == 40))
		this.activeTab = this.tabs[(this.tabs.indexOf(this.activeTab) - 1 + this.tabs.length) % this.tabs.length];
	else if (event.ctrlKey && (event.key == '`' || event.keyCode == 192 || event.keyCode == 38 || event.keyCode == 39))
		this.activeTab = this.tabs[(this.tabs.indexOf(this.activeTab) + 1) % this.tabs.length];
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
}

// An enabled module can be the DNS filter (the current one stays selectable)
dnsAvailable(module: string) {
	return module == this.dnsModule || this.global.modulesData.some(m => m.module == module && m.enabled !== false);
}

async save() {
	const security = { adminSudo:this.adminSudo, autoLogin:this.autoLogin, newUserNeedsApproval:this.newUserNeedsApproval, signInNotification:this.signInNotification, includeTorrent:!this.torrentDisable };
	const data = { security:{ ...security, sshKeys:this.sshKeys }, timezone:this.selectedTimezone, dns:this.dnsModule };
	const ret = await this.httpClient.post("/_app_/auth/settings/save", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.global.consolelog(2, "Auth settings/save: ", ret);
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
	this.global.modulesDataPrepare();
	this.dSave = true;
}

async refresh() {
	const ret = await this.httpClient.get("/_app_/auth/refresh", {headers:{"content-type": "application/json"}}).toPromise();
	this.global.consolelog(2, "Auth Refresh: ", ret);
	this.global.presentToast("Modules have been refreshed.", "success");
	this.global.modulesDataPrepare();
}

async wifiG() {
	const ret = await this.httpClient.get("/_app_/auth/settings/wifi", {headers:{"content-type": "application/json"}}).toPromise();
	this.global.consolelog(2, "Auth settings/wifi: ", ret);
}

async wifiApply() {
	const ret = await this.httpClient.get("/_app_/auth/settings/wifi-apply", {headers:{"content-type": "application/json"}}).toPromise();
	this.global.consolelog(2, "Auth settings/wifi-apply: ", ret);
}

async getSshKeys() {
	this.sshKeys = await this.httpClient.get( "/_app_/auth/settings/sshkeys", { responseType: "text" }).toPromise();
	this.dSshKeys = false;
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
	this.timezoneZones = (data.default ?? data).map(zone => ({ timezone: Settings.timezoneAliases[zone.timezone] ?? zone.timezone, points: zone.points }));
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
