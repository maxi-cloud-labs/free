import { Injectable } from '@angular/core';
import { CanActivate, ActivatedRouteSnapshot, RouterStateSnapshot, Router } from '@angular/router';
import { HttpClient } from '@angular/common/http';
import { Platform } from '@ionic/angular';
import { NavController, AlertController, MenuController } from '@ionic/angular';
import { PopoverController } from '@ionic/angular';
import { App } from '@capacitor/app';
import { Device } from '@capacitor/device';
import { Preferences } from '@capacitor/preferences';
import { InAppReview } from '@capacitor-community/in-app-review';
import { TranslateService } from '@ngx-translate/core';
import { Subject } from 'rxjs';
import { ToastrService } from 'ngx-toastr';
import { environment } from '../environments/environment';
import FingerprintJS from '@fingerprintjs/fingerprintjs';
import { Settings, CategoriesEx, CategoriesOrg } from './myinterface';
import { VERSION } from './version';

declare var appConnectToggle: any;
declare var appLanguage: any;
declare var appDeveloper;
declare var appServerReceiveHtml: any;
declare var thisglobal: any;

@Injectable({
	providedIn: "root"
})

export class Global implements CanActivate {
languages = [
	{ code:"en", name:"English" },
	{ code:"fr", name:"Français" },
	{ code:"it", name:"Italiano" },
	{ code:"de", name:"Deutsch" },
	{ code:"es", name:"Español" },
	{ code:"pt", name:"Português" },
	{ code:"ja", name:"日本語" },
	{ code:"ko", name:"한국어" },
	{ code:"zh", name:"简体中文" }
];
modulesDefault;
modulesMeta;
developer: boolean = false;
demo: boolean = false;
splashDone = false;
VERSION: string = VERSION;
SERVERURL: string = "https://maxi.cloud";
activateUrl: string;
settings: Settings = { lang:"en", powerUser:false, tags:[], dontShowAgain:[], welcomeTourShown:false } as Settings;
refreshUI:Subject<any> = new Subject();
previousToastID;
session;
modulesData = [];
sidebarFilterType = "";
sidebarSearchTerm = "";
statsIntervalId;
statsPeriod = 30;
statsData;
setupUIProgress = 0;
setupUIDesc = "";
resetUIModules: string[] = [];
showTerminal: boolean = true;
// Websocket (appWrapper.js) 0:off 1:connecting 2:connected
connectedWS: number = 0;
// connection (websocket or BLE) and communication (received messages) events
communicationEvent:Subject<any> = new Subject();

constructor(public plt: Platform, private toastr: ToastrService, private router: Router, private navCtrl: NavController, private alertCtrl: AlertController, private menu: MenuController, private translate: TranslateService, public popoverController: PopoverController, private httpClient: HttpClient) {
	if (!this.splashDone) {
		const params = new URLSearchParams(window.location.search);
		if (params.get("dev") != null)
			this.developerSet(true);
	}
	this.httpClient.get("/assets/modulesmeta.json").toPromise().then(data => { this.modulesMeta = data; });
	this.httpClient.get("/assets/modulesdefault.json").toPromise().then(data => { this.modulesDefault = data; });
	this.developer = this.developerGet();
	appDeveloper = this.developer;
	thisglobal = this;
	this.consolelog(0, "%c⛅ mAxI.cloud: my Data, my AI, my Sovereignty 🚀", "font-weight:bold; font-size:x-large;");
	this.consolelog(0, "%cDocs: https://docs.maxi.cloud", "font-weight:bold; font-size:large;");
	this.consolelog(0, "%cVersion: " + this.VERSION, "background-color:#646464; border-radius:5px; padding:5px;");
	this.consolelog(0, "%cPlease give a ⭐ to this project at:", "color:black; background-color:#fef9c2; border-radius:5px; padding:5px;");
	this.consolelog(0, "%chttps://github.com/maxi-cloud-labs/free", "border:1px solid white; border-radius:5px; padding:5px; font-weight:bold;");
	this.consolelog(1, "Platform: " + this.plt.platforms());
	navCtrl.setDirection("forward");
	translate.setDefaultLang("en");
	this.consolelog(1, "Default browser language: " + translate.getBrowserLang());
	this.changeLanguage(this.translate.getBrowserLang());
	this.AuthStatus();
	this.getSession();
	this.getVisitorHash();
}

consolelog(level, ...st) {
	if (level == 0 || this.developer)
		console.log(...st);
}

async getVisitorHash() {
	const fp = await FingerprintJS.load();
	const result = await fp.get();
	const visitorId = result.visitorId;
	this.consolelog(1, "Fingerprint: " + visitorId);
	return visitorId;
}

getCookie(name) {
	const allCookies = document.cookie;
	const nameEQ = name + "=";
	const ca = document.cookie.split(';');
	for(let i=0; i < ca.length; i++) {
		let c = ca[i];
		while (c.charAt(0) === ' ') c = c.substring(1, c.length);
		if (c.indexOf(nameEQ) === 0)
			return decodeURIComponent(c.substring(nameEQ.length, c.length));
	}
	return null;
}

async getExternalIP() {
	try {
		let response = await fetch(this.SERVERURL + "/master/ip.json");
		if (!response.ok)
			response = await fetch("https://api.ipify.org?format=json");
		if (response.ok) {
			const data = await response.json();
			return data["ip"];
		}
    } catch (error) {
        console.error("Cannot get external IP address", error);
    }
	return "";
}

async AuthStatus() {
	const ret = await this.httpClient.get("/_app_/auth/status", {headers:{"content-type": "application/json"}}).toPromise();
	if (ret["demo"] === true) {
		this.demo = true;
	}
	this.consolelog(2, "Auth Status: ", ret);
}

developerSet(a = null) {
	if (a === null)
		this.developer = !this.developer;
	else
		this.developer = a;
	sessionStorage.setItem("developer", String(this.developer));
}

developerGet() {
	if (sessionStorage.getItem("developer") === null) {
		const val = window.location.hostname == "localhost" && window.location.port == "8100";
		sessionStorage.setItem("developer", String(val));
		return val;
	} else
		return sessionStorage.getItem("developer") === "true";
}

async getSession() {
	this.session = await this.httpClient.get("/_app_/auth/get-session", {headers:{"content-type": "application/json"}}).toPromise();
	this.consolelog(2, "Auth get-session: ", this.session);
	if (this.session != null) {
		const jwt = await this.httpClient.get("/_app_/auth/token", {headers:{"content-type": "application/json"}}).toPromise();
		this.settings = JSON.parse(this.session.user.settings);
		await this.translate.use(this.settings.lang);
		await this.modulesDataPrepare();
		this.statsStartPolling();
	}
}

async logout() {
	const data = { token:this.session?.session?.token };
	try {
		const ret = await this.httpClient.post("/_app_/auth/revoke-session", JSON.stringify(data), {headers:{"content-type": "application/json"}}).toPromise();
		this.consolelog(2, "Auth revoke-session: ", ret);
	} catch(e) {}
	this.session = null;
}

async logoutRedirect() {
	await this.logout();
	this.consolelog(1, "logout");
	await this.router.navigate(["/login"]);
}

async settingsSave() {
	try {
		const ret = await this.httpClient.post("/_app_/auth/profile/save", JSON.stringify(this.settings), {headers:{"content-type": "application/json"}}).toPromise();
		this.consolelog(2, "Auth settings-user/save: ", ret);
	} catch(e) {}
}

async backButtonAlert() {
	const alert = await this.alertCtrl.create({
		message: this.mytranslateP("splash", "Do you want to leave this application?"),
		buttons: [{
			text: "cancel",
			role: "cancel"
		},{
			text: "Close App",
			handler: () => {
				App.exitApp();
			}
		}]
	});
	await alert.present();
}

async presentQuestion(hd, st, msg, key:string = "") {
	if (key != "" && this.settings.dontShowAgain.includes(key))
		return false;
	let checked = false;
	let yesClicked = false;
	const question = await this.alertCtrl.create({
		cssClass: "modern-alert white-space-pre-wrap",
		header: hd,
		subHeader: st,
		message: msg,
		buttons: [{
			text: "Yes", handler: (data) => { yesClicked = true; if (data !== undefined && data.length > 0 && data[0]) checked = true; }
		}, {
			text: "No", cssClass: "secondary", handler: (data) => { yesClicked = false; if (data !== undefined && data.length > 0 && data[0]) checked = true; }
		}],
		inputs: key != "" ? [{ label:"Don't show again", type:"checkbox", checked:false, value:true }] : []
	});
	await question.present();
	await question.onDidDismiss();
	if (checked) {
		this.settings.dontShowAgain.push(key);
		this.settingsSave();
	}
	return yesClicked;
}

async changeLanguage(st) {
	if (st != this.settings.lang) {
		this.settings.lang = st;
		await this.translate.use(this.settings.lang);
		this.settingsSave();
		// Relayed by better-auth to the app screen if alive
		appLanguage(this.settings.lang);
	}
}

mytranslateP(page, st) {
	const inp = page + "." + st;
	const ret = this.translate.instant(page + "." + st);
	return ret == "" ? (this.developer && this.settings.lang != "en" ? ("##" + st + "##") : st) : ret == inp ? (this.developer ? ("##" + st + "##") : st) : ret;
}

mytranslate(st) {
	return this.mytranslateP(this.router.url.replace(/^\/|(\?).*$/g, "") || "modern", st);
}

mytranslateG(st) {
	return this.mytranslateP("global", st);
}

mytranslateK(st) {
	return this.mytranslateP("keywords", st);
}

mytranslateMT(st) {
	return this.mytranslateP("title", st);
}

mytranslateMD(st) {
	return this.mytranslateP("description", st);
}

async sleepms(ms) {
	return new Promise(resolve => setTimeout(resolve, ms));
}

openHome() {
	if (this.router.url == "/")
		this.refreshUI.next("reset");
}

async openModuleClick(event, identifier:number|string) {
	let id = identifier;
	if (typeof identifier == "string")
		id = this.modulesDataFindId(identifier);
	if (this.demo) {
		event.preventDefault();
		const module = this.modulesData[id].module;
		const subdomain = this.modulesData[id].alias[0] ?? module;
		const page = this.modulesData[id].homepage ?? "";
		this.router.navigate(["/launch"], { queryParams: { module, subdomain, page } });
	} else if (this.modulesData[id].notReady != 0) {
		event.preventDefault();
		if (this.session._core_.info.setup.startsWith("progress"))
			this.presentToast("The setup of this module is under progress. It should be ready shortly...");
		else if (this.session._core_.info.setup == "done1") {
			if (this.modulesData[id].notReady == 3)
				this.presentToast("The module is being set up. Please wait...", "warning");
			else {
				this.presentToast("The setup for the module '" + this.modulesData[id].name + "' has started. You will be notified of completion.", "info", {}, true);
				this.modulesData[id].notReady = 3;
				this.refreshUI.next("refresh");
				this.moduleReset_(id);
			}
		}
	}
}

openCModuleHref(identifier:number|string) {
	let id = identifier;
	if (typeof identifier == "string")
		id = this.modulesDataFindId(identifier);
	if (!this.modulesData[id]?.web)
		return null;
	const subdomain = this.modulesData[id].alias[0] ?? this.modulesData[id].module;
	const page_ = this.modulesData[id].homepage ?? "";
	if (this.demo)
		return "/launch?name=" + this.modulesData[id].module + "&subdomain=" + subdomain + "&page=" + page_;
	else
		return location.protocol + "//" + location.host + "/m/" + subdomain + page_;
}

openCModuleTarget(identifier:number|string) {
	let id = identifier;
	if (typeof identifier == "string")
		id = this.modulesDataFindId(identifier);
	if (this.demo || !this.modulesData[id]?.web)
		return "_self";
	else
		return "_blank";		
}

async openCModuleClick(event, identifier:number|string, t = null) {
	let id = identifier;
	if (typeof identifier == "string")
		id = this.modulesDataFindId(identifier);
	if (!this.modulesData[id].web) {
		event.preventDefault();
		if (t)
			t.info(this.modulesData[id].module);
		return;
	}
	if (this.demo) {
		event.preventDefault();
		const subdomain = this.modulesData[id].alias[0] ?? this.modulesData[id].module;
		const page_ = this.modulesData[id].homepage ?? "";
		this.router.navigate(["/launch"], { queryParams: {
			module: this.modulesData[id].module,
			subdomain,
			page: page_
		} });
	} else {
		if (this.modulesData[id].notReady != 0) {
			event.preventDefault();
			if (this.session._core_.info.setup.startsWith("progress"))
				this.presentToast("The setup of this module is under progress. It should be ready shortly...");
			else if (this.session._core_.info.setup == "done1") {
				if (this.modulesData[id].notReady == 3)
					this.presentToast("The module is being set up. Please wait...", "warning");
				else if (await (this.presentQuestion("First-time setup", "Do you want to setup this module now?", "You will be notified when the module is ready."))) {
					this.presentToast("The setup for the module '" + this.modulesData[id].name + "' has started. You will be notified of completion.", "info", {}, true);
					this.modulesData[id].notReady = 3;
					this.refreshUI.next("refresh");
					this.moduleReset_(id);
				}
			}
		}
	}
}

async moduleReset_(id) {
	const module = this.modulesData[id].module;
	const data = { module };
	const ret = await this.httpClient.post("/_app_/auth/module/reset", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.consolelog(2, "Auth module-reset: ", ret);
	if (this.modulesData[id].notReady == 0)
		return;
	if (ret?.["status"] == "success")
		this.statusRefresh({ module, state:"finish" });
	else if (ret?.["status"] == "error") {
		this.modulesData[id].notReady = 2;
		this.presentToast("The setup of the module '" + this.modulesData[id].name + "' failed.", "error");
		this.refreshUI.next("refresh");
	}
}

async moduleReset(id) {
	if (await this.presentQuestion("Reset " + this.modulesData[id].name + " (" + this.modulesData[id].title + ")", "WARNING! All data will be lost", "Are you sure to reset this app?"))
		if (await this.presentQuestion("Reset \"" + this.modulesData[id].title + "\" (" + this.modulesData[id].name + ")", "WARNING! All data will be lost", "This is your last chance. All data of this app will be erased and won't be recoverable. Are you absolutely sure to reset this module?")) {
			this.presentToast("The module '" + this.modulesData[id].name + "' is being resetted. You will be notified of completion.", "info", {}, true);
			this.modulesData[id]["notReady"] = 1;
			this.moduleReset_(id);
		}
}

async moduleRefresh(id) {
	const data = { services:this.modulesData[id].services };
	const ret = await this.httpClient.post("/_app_/auth/module/refresh", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.consolelog(2, "Auth module-refresh: ", ret);
	this.presentToast("The service associated to the app '" + this.modulesData[id].name + "' has been restarted!", "success");
}

async presentAlert(hd, st, msg, key:string = "") {
	if (key != "" && this.settings.dontShowAgain.includes(key))
		return;
	let checked = false;
	const alert = await this.alertCtrl.create({
		cssClass: "modern-alert basic-alert",
		header: hd,
		subHeader: st,
		message: msg,
		buttons: [{ text:"OK", handler: data => { if (data !== undefined && data.length > 0 && data[0]) checked = true; } }],
		inputs: key != "" ? [{label:"Don't show again", type:"checkbox", checked:false, value:true}] : []
	});
	await alert.present();
	await alert.onDidDismiss();
	if (checked) {
		this.settings.dontShowAgain.push(key);
		this.settingsSave();
	}
}

dismissToast() {
	if (this.previousToastID)
		this.toastr.remove(this.previousToastID);	
}

presentToast(message:string);
presentToast(message:string, type:string);
presentToast(message:string, type:string, options:object);
presentToast(message:string, type:string, options:object, toberemoved:boolean);
presentToast(message, type:string = "info", options: object = {}, toberemoved: boolean = false) {
	const o = { progressBar:true, closeButton:true, ...options };
	if (this.previousToastID)
		this.toastr.remove(this.previousToastID);
	const t = this.toastr[type](message, "", o);
	if (toberemoved)
		this.previousToastID = t.toastId;
}

async platform() {
	if (this.plt.is("ios") && this.plt.is("cordova"))
		return "ios";
	else if (this.plt.is("android") && this.plt.is("cordova"))
		return "android";
	else
		return "web";
}

isPlatform(a) {
	if (a == "androidios")
		return (this.plt.is("android") || this.plt.is("ios")) && this.plt.is("cordova");
	else if (a == "android")
		return this.plt.is("android") && this.plt.is("cordova");
	else if (a == "ios")
		return this.plt.is("ios") && this.plt.is("cordova");
	else if (a == "web")
		return !((this.plt.is("android") && this.plt.is("cordova")) || (this.plt.is("ios") && this.plt.is("cordova")));
	else
		return false;
}

getMonth(a) {
	if (typeof a == "undefined")
		return "";
	else if (a.indexOf("0101") != -1)
		return "January";
	else if (a.indexOf("0202") != -1)
		return "February";
	else if (a.indexOf("0303") != -1)
		return "March";
	else if (a.indexOf("0404") != -1)
		return "April";
	else if (a.indexOf("0505") != -1)
		return "May";
	else if (a.indexOf("0606") != -1)
		return "June";
	else if (a.indexOf("0707") != -1)
		return "July";
	else if (a.indexOf("0808") != -1)
		return "August";
	else if (a.indexOf("0909") != -1)
		return "September";
	else if (a.indexOf("1010") != -1)
		return "October";
	else if (a.indexOf("1111") != -1)
		return "November";
	else if (a.indexOf("1212") != -1)
		return "December";
	return "";
}

permissions(st) {
	if (st == "public")
		return "Public";
	else if (st == "local")
		return "Local Network";
	else if (st == "hardware")
		return "Hardware";
	else if (st == "admin")
		return "Admin";
	else if (st == "user")
		return "User";
	else
		return null;
}

colorWord(st, bckgd = true) {
	if (st == "disabled")
		return (bckgd ? "bg-red-100 " : "") + "text-red-800";

	if (st == "public")
		return (bckgd ? "bg-green-100 " : "") + "text-green-800";
	if (st == "local")
		return (bckgd ? "bg-yellow-100 " : "") + "text-yellow-800";
	if (st == "admin")
		return (bckgd ? "bg-yellow-100 " : "") + "text-yellow-800";
	if (st == "user")
		return (bckgd ? "bg-purple-100 " : "") + "text-purple-800";

	if (CategoriesEx[st])
		return (bckgd ? "bg-" + CategoriesEx[st].color + "-100 " : "") + "text-" + CategoriesEx[st].color + "-600";
	if (CategoriesOrg[st])
		return (bckgd ? "bg-" + CategoriesOrg[st].color + "-100 " : "") + "text-" + CategoriesOrg[st].color + "-600";
	if (st == "")
		return (bckgd ? "bg-white " : "") + "text-white";
/*
bg-yellow-100 text-yellow-600
bg-purple-100 text-purple-600
bg-blue-100 text-blue-600
bg-teal-100 text-teal-600
bg-cyan-100 text-cyan-600
bg-orange-100 text-orange-600
bg-lime-100 text-lime-600
bg-white text-white
*/
	return (bckgd ? "bg-gray-100 " : "") + "text-gray-600";
}
 
colorWord3(st) {
	if (CategoriesEx[st])
		return "bg-" + CategoriesEx[st].color + "-600";
	if (CategoriesOrg[st])
		return "bg-" + CategoriesOrg[st].color + "-600";
/*
bg-yellow-600
bg-purple-600
bg-blue-600
bg-teal-600
bg-cyan-600
bg-orange-600
bg-lime-600
*/
	return "bg-gray-600";
}

colorPercent(p, limits = [ 80, 50 ]) {
	if (p >= limits[0])
		return "bg-red-600";
	else if (p >= limits[1])
		return "bg-yellow-600";
	else
		return "bg-green-600";
}

formatCount(count) {
	if (count >= 1_000_000) {
		const rounded = (count / 1_000_000).toFixed(2);
		return rounded + "M";
	} else if (count >= 1000) {
		const rounded = (count / 1000).toFixed(1);
		return rounded + "k";
	} else
		return "" + count;
}

torrentDisabled() {
	return this.session?._core_?.security?.includeTorrent === false;
}

async modulesDataPrepare() {
	this.modulesData.length = 0;
	const modules = await this.httpClient.get("/_app_/auth/modules/data").toPromise();
	Object.entries(this.modulesMeta).forEach(([key, value]) => {
		if (this.modulesDefault[key] === undefined)
			this.consolelog(1, "Error: " + key + " not in modulesdefault");
		else if ((this.modulesDefault[key]["web"] === true && this.modulesMeta[key]["web"] !== true) || (this.modulesDefault[key]["web"] !== true && this.modulesMeta[key]["web"] === true))
			this.consolelog(1, "Error: " + key + " discrepancy web flag");
	});
	Object.entries(this.modulesDefault).forEach(([key, value]) => {
		if (this.modulesMeta[key] === undefined) {
			this.consolelog(1, "Error: " + key + " not in modulesmeta");
			return;
		}
		if (value["reservedToFirstUser"] === true && this.session.user.username != this.session._core_.info.name)
			return;
		if (this.session.user.role == "user" && !value["web"])
			return;
		if (this.torrentDisabled() && this.modulesMeta[key]["category"] == "Torrent")
			return;
		value["enabled"] = modules[key]?.enabled ?? value["enabled"] ?? true;
		value["notReady"] = modules[key]?.["setupDone"] !== true && value["setup"] === true && !this.demo ? 2 : 0;
		value["permissions"] = modules[key]?.permissions ?? value["permissions"];
		if (this.session.user.role == "user" && !(value["permissions"].includes("public") || value["permissions"].includes("user")))
			return;
		if (value["web"] !== true) {
			value["permissions"] = ["admin"];
			value["web"] = false;
			value["enabled"] = true;
		}
		value["alias"] = [...(value["alias"] ?? []), ...(modules[key]?.alias ?? [])];
		if (value["web"]) {
			const ll = value["alias"].length > 0 ? value["alias"][0] : key;
			value["link"] = location.protocol + "//" + location.host + "/m/" + ll;
			value["link2"] = "https://" + ll + "." + (this.session?.["_core_"]?.["info"]?.["name"] ?? "") + ".maxi.cloud";
			if (value["homepage"]) {
				value["link"] += value["homepage"];
				value["link2"] += value["homepage"];
			}
			value["link"] = value["link"].toLowerCase();
			value["link2"] = value["link2"].toLowerCase();
		}
		Object.entries(this.modulesMeta[key]).forEach(([key2, value2]) => {
			value[key2] = value2;
		});
		value["tag"] = this.settings.tags.includes(key) ?? false;
		const items = [
			value["module"],
			value["name"],
			value["title"],
			value["category"],
			...value["keywords"],
			...value["proprietary"],
			...value["alias"],
		].filter(item => item !== "").map(v => v.toLowerCase());
		value["hayStack"] = [...new Set(items)];
		this.modulesData.push(value);
	});
	this.refreshUI.next("modules");
	if (this.session.user.role == "admin" && this.session._core_.info.setup.startsWith("progress"))
		this.setup2Start(false);
}

async setup2Start(start) {
	if (start) {
		const ret = await this.httpClient.get("/_app_/auth/modules/setup2", {headers:{"content-type": "application/json"}}).toPromise();
		this.consolelog(2, "Auth setup2: ", ret);
		this.session._core_.info.setup = "progress2";
	}
	appConnectToggle(true);
	this.presentToast("First-time setup is under progress...", "warning");
	this.setupUIDesc = "initialization";
	this.setupUIProgress = 1;
	this.refreshUI.next("refresh");
}

// Display names of the modules being reset, for the banner
resetUINames() {
	return this.resetUIModules.map(m => this.modulesData[this.modulesDataFindId(m)].name).join(", ");
}

modulesDataFindId(m) {
	let ret = 0;
	this.modulesData.forEach((data, index) => {
		if (data["module"] == m)
			ret = index;
	});
	return ret;
}

// Messages from the websocket and from BLE (setup page only)
communicationReceive(st) {
	const data = JSON.parse(st);
	if (data.a === "state")
		appServerReceiveHtml(st, 0);
	else if (data.a === "status")
		this.statusRefresh(data);
	else
		this.communicationEvent.next({ msg:"communication", data:data });
}

async statusRefresh(data) {
	if (!this.modulesData.length)
		return;
	if (data.progress)
		this.setupUIProgress = data.progress;
	if (data.module === "_setup_" && data.state === "finish") {
		this.setupUIProgress = 0;
		this.setupUIDesc = "";
		this.modulesData.forEach((data) => { data["notReady"] = 0; });
		this.presentToast("First-time setup is now complete!", "success", { timeout:0 });
	} else if (data.module && data.state === "start") {
		if (this.session._core_.info.setup.startsWith("progress")) {
			this.setupUIDesc = "module: " + data.module;
			this.modulesData[this.modulesDataFindId(data.module)]["notReady"] = 1;
		} else {
			// Reset of a single module: 3 so that a click on it doesn't start another reset
			if (!this.resetUIModules.includes(data.module))
				this.resetUIModules.push(data.module);
			this.modulesData[this.modulesDataFindId(data.module)]["notReady"] = 3;
		}
	} else if (data.module && data.state === "error") {
		this.resetUIModules = this.resetUIModules.filter(m => m !== data.module);
	} else if (data.module && data.state === "finish") {
		this.resetUIModules = this.resetUIModules.filter(m => m !== data.module);
		this.modulesData[this.modulesDataFindId(data.module)]["notReady"] = 0;
		if (!this.session._core_.info.setup.startsWith("progress"))
			this.presentToast("The module '" + this.modulesData[this.modulesDataFindId(data.module)].name + "' is now ready.", "success");
	}
	this.refreshUI.next("refresh");
}

async statsPolling() {
	this.statsData = await this.httpClient.get("/_app_/auth/stats", {headers:{"content-type": "application/json"}}).toPromise();
	this.refreshUI.next("onlySidebar");
}

statsPeriodChange(incDir) {
	if (incDir > 0) {
		if (this.statsPeriod >= 10)
			this.statsPeriod = 30;
		else if (this.statsPeriod >= 5)
			this.statsPeriod = 10;
		else if (this.statsPeriod >= 1)
			this.statsPeriod = 5;
		else
			this.statsPeriod = 1;
	} else {
		if (this.statsPeriod >= 30)
			this.statsPeriod = 10;
		else if (this.statsPeriod >= 10)
			this.statsPeriod = 5;
		else if (this.statsPeriod >= 5)
			this.statsPeriod = 1;
	}
	this.statsStopPolling();
	this.statsStartPolling();
}

statsStartPolling() {
	this.statsPolling();
	this.statsIntervalId = setInterval(async () => { this.statsPolling(); }, 1000 * this.statsPeriod);
}

statsStopPolling() {
	if (this.statsIntervalId)
		clearInterval(this.statsIntervalId);
}

canActivate(route: ActivatedRouteSnapshot, state: RouterStateSnapshot) {
	this.activateUrl = state.url;
	return this.splashDone ? true : this.router.createUrlTree(["/splash"]);
}

}
