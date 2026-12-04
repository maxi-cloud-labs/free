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
dSave: boolean = true;
dWiFi: boolean = true;
externalIP = "";
currentTime: string = "";
selectedTimezone: string = "America/Los_Angeles";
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
		if (!this.global.developer && !ipv4Regex.test(window.location.hostname) && !this.global.demo && this.externalIP == this.global.session?.cloud?.hardware?.externalIP && this.global.session?.cloud?.hardware?.internalIP != "")
			this.global.presentToast("You seem to be on the same network as the " + global.session?.cloud?.hardware?.model + ". You can have direct access through <a href='http://" + this.global.session?.cloud?.hardware?.internalIP + "' class='underline' target='_blank'>http://" + this.global.session?.cloud?.hardware?.internalIP + "</a>", "info", { timeOut:10000, enableHtml:true });
	});
	this.updateTime();
	this.timer = setInterval(() => { this.updateTime(); }, 1000);
	this.certificateGetInfo();
}

ngAfterViewInit() {
	if (this.global.session?.cloud?.hardware?.disk?.startsWith("/dev/mmcblk"))
		this.global.presentToast(this.L("It seems that you are using a micro SD card. This OS requires a high performance disk, so we recommend to use a NVMe SSD."), "warning", { timeOut:0 });
	if (this.global.session?.cloud?.hardware?.mem < 8)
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
}

async save() {
	const security = { adminSudo:this.adminSudo, autoLogin:this.autoLogin, newUserNeedsApproval:this.newUserNeedsApproval, signInNotification:this.signInNotification, includeTorrent:!this.torrentDisable };
	const data = { security:{ ...security, sshKeys:this.sshKeys }, timezone:this.selectedTimezone };
	const ret = await this.httpClient.post("/_app_/auth/settings/save", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.global.consolelog(2, "Auth settings/save: ", ret);
	if (ret?.["status"] !== "success") {
		this.global.presentToast(this.L("Settings could not be saved."), "error");
		return;
	}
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

onTimezoneChange(event: Event) {
	const selectElement = event.target as HTMLSelectElement;
	this.selectedTimezone = selectElement.value;
	this.updateTime();
}

}
