import { Component, ViewChild, ElementRef, ChangeDetectorRef } from '@angular/core';
import { Router } from '@angular/router';
import { IonModal } from '@ionic/angular';
import { FormGroup, Validators, FormBuilder } from '@angular/forms';
import { HttpClient } from '@angular/common/http';
import { Global } from '../env';
import { Certificate } from '../certificate';
import { BleService } from '../ble';

declare var appConnectToggle: any;
declare var appSend: any;

@Component({
	selector: 'app-setup',
	templateUrl: 'setup.page.html',
	standalone: false
})

export class Setup {
L(st) { return this.global.mytranslate(st); }
@ViewChild("name1E") name1E: ElementRef;
@ViewChild("displayname2E") displayname2E: ElementRef;
@ViewChild("ssid3E") ssid3E: ElementRef;
@ViewChild("modalWait") modalWait: IonModal;
password2Show:boolean = false;
password3Show:boolean = true;
progress:boolean = false;
showDomain:boolean = true;
showPassword:boolean = false;
showWiFi:boolean = false;
formDomain: FormGroup;
formPassword: FormGroup;
formWiFi: FormGroup;
hasBlurredOnce: boolean = false;
errorSt = null;
ssids = null;
production = false;
modalWaitMsg = "";
server = "";
// Page opened as https://<ip>: setup without maxi.cloud possible (no frp, no Let's Encrypt certificate)
isIP = /^(\d{1,3}\.){3}\d{1,3}$|^\[/.test(window.location.hostname);
localOnly = false;

constructor(public global: Global, private router: Router, private httpClient: HttpClient, private cdr: ChangeDetectorRef, private fb: FormBuilder, public ble: BleService) {
	global.refreshUI.subscribe(event => {
		this.cdr.detectChanges();
	});
	global.communicationEvent.subscribe((event) => {
		if (event.msg == "communication")
			this.handleBleMessage(event.data);
		if (event.msg == "connection" && ble.connectedBLE == 2)
			setTimeout(() => { this.ble.writeData({ a:"cloud" }); }, 2000);
		if (event.msg == "connection" && global.connectedWS == 2)
			setTimeout(() => { appSend({ a:"cloud" }); }, 100);
	});
	this.formDomain = fb.group({
		"name1": [ "", [ this.checkname1 ] ],
		"shortname1": [ "", [ this.checkShortname1 ] ],
		"domain1": [ "", [ this.checkDomain1.bind(this) ] ],
		"terms1": [ false, Validators.requiredTrue ]
	}, { validator: this.checkFormDomain } );
	this.formPassword = fb.group({
		"displayname2": [ "", [ Validators.required, Validators.minLength(2) ] ],
		"email2": [ "", [ Validators.required, Validators.email ] ],
		"password2": [ "", [ Validators.required, Validators.minLength(6) ] ],
		"password2Confirm": [ "", [Validators.required ] ]
	}, { validator: this.checkFormPassword });
	this.formWiFi = fb.group({
		"ssid3": [ "", [ Validators.required, Validators.minLength(1) ] ],
		"password3": ["", [Validators.minLength(8), Validators.maxLength(63)]]
	});
	if (this.isIP)
		appConnectToggle(true);
	const params = new URLSearchParams(window.location.search);
	if (params.has("cert") || params.has("certificate"))
		this.production = true;
	if (params.has("server"))
		this.server = params.get("server");
}

async ngOnInit() {
	this.show_Domain();
}

async handleBleMessage(data) {
	if (data.a === "cloud") {
		if (data.info?.name !== undefined) {
			try {
				this.ble.disconnect();
			} catch(e) {}
			await this.global.presentAlert("Denial", "This hardware is already setup. You need to reset it.", "Press the two bottom buttons at the same time and follow the instructions on screen.");
			this.router.navigate(["/find"]);
		} else if (this.errorSt == "You need to connect to your hardware")
			this.doDomain();
	} else if (data.a === "setup") {
		if (data.success === 1) {
			this.progress = false;
			this.cdr.detectChanges();
			const url = this.localOnly ? "https://" + window.location.host : "https://" + this.name1.value + ".maxi.cloud";
			await this.global.presentAlert("Success!", "Your hardware is setting up!", "You will need to login at " + url);
			document.location.href = url;
		} else {
			this.errorSt = "An error occured, please try again.";
			this.progress = false;
			this.cdr.detectChanges();
		}
	} else if (data.ssids)
		this.ssids = data.ssids;
}

// Pre-fill the SSID field from a scanned network
selectSsid(ssid) {
	this.ssid3.setValue(ssid);
	this.ssid3.markAsTouched();
	this.ssid3E.nativeElement.focus();
}

handleBlur(event, element) {
	const inputElement = event.target as HTMLInputElement;
	if (!this.hasBlurredOnce) {
		if (!inputElement.value)
			element.markAsUntouched();
		this.hasBlurredOnce = true;
	}
}

passwordStrength(password) {
	if (!password) return "weak";
	let score = 0;
	if (password.length >= 8) score += 1;
	if (password.length >= 12) score += 1;
	if (/[a-z]/.test(password)) score += 1;
	if (/[A-Z]/.test(password)) score += 1;
	if (/[0-9]/.test(password)) score += 1;
	if (/[^A-Za-z0-9]/.test(password)) score += 1;
	if (score <= 2) return "weak";
	if (score <= 4) return "medium";
	return "strong";
}

passwordStrengthPercentage(password) {
    if (!password) return 0;
    let score = 0;
    if (password.length >= 8) score += 1;
    if (password.length >= 12) score += 1;
    if (/[a-z]/.test(password)) score += 1;
    if (/[A-Z]/.test(password)) score += 1;
    if (/[0-9]/.test(password)) score += 1;
    if (/[^A-Za-z0-9]/.test(password)) score += 1;
    return Math.min((score / 6) * 100, 100);
}

checkFormDomain = () => {
	if (this.server != "")
		return null;
	if (this.ble.connectedBLE != 2 && this.global.connectedWS != 2 && this.formDomain?.controls?.terms1?.value)
		this.errorSt = "You need to connect to your hardware";
	return (this.ble.connectedBLE == 2 || this.global.connectedWS == 2) ? null : { "notconnected": true };
}

checkname1(group: FormGroup) {
	return /[a-z0-9]{4,20}$/i.test(group.value) ? null : {"invalid": true};
}

checkShortname1(group: FormGroup) {
	return /[a-z0-9]{2,20}$/i.test(group.value) ? null : {"invalid": true};
}

checkDomain1(group: FormGroup) {
	if (group.value == "")
		this.errorSt = null;
	return group.value == "" || /^[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,6}$/i.test(group.value) ? null : {"invalid": true};
}

checkFormPassword(group: FormGroup) {
	return group.controls.password2.value == group.controls.password2Confirm.value ? null : {"mismatch": true};
}

async verifyDns(st) {
	this.progress = true;
	const ret = await this.httpClient.post(this.global.SERVERURL + "/master/setup-check-dns.json", "domain=" + encodeURIComponent(st), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise();
	this.global.consolelog(2, "Master dns", ret);
	let res = false;
	if (Array.isArray(ret))
		ret.forEach((dns) => {
			if (/^ns[1-2]\.maxi\.cloud$/i.test(dns))
				res = true;
		});
	this.errorSt = res ? null : "DNS doesn't point correctly.";
	this.progress = false;
	this.cdr.detectChanges();
	return res;
}

async wifiScan() {
	const data = { a:"wifi-scan" }
	if (this.global.connectedWS == 2)
		appSend(data);
	else if (this.ble.connectedBLE == 2)
		this.ble.writeData(data);
	else
		alert("Hardware not connected");
}

connectToggle() {
	this.ble.connectToggle();
}

get name1() { return this.formDomain.get("name1"); }
get shortname1() { return this.formDomain.get("shortname1"); }
get domain1() { return this.formDomain.get("domain1"); }
get terms1() { return this.formDomain.get("terms1"); }
get email2() { return this.formPassword.get("email2"); }
get displayname2() { return this.formPassword.get("displayname2"); }
get password2() { return this.formPassword.get("password2"); }
get password2Confirm() { return this.formPassword.get("password2Confirm"); }
get ssid3() { return this.formWiFi.get("ssid3"); }
get password3() { return this.formWiFi.get("password3"); }

// The domain fields only make sense with maxi.cloud; terms must still be agreed
toggleLocalOnly(event) {
	this.localOnly = event.target.checked;
	for (const control of [this.name1, this.shortname1, this.domain1])
		if (this.localOnly)
			control.disable();
		else
			control.enable();
	this.errorSt = null;
	this.cdr.detectChanges();
}

show_Domain() {
	this.showDomain = true;
	this.showPassword = false;
	this.showWiFi = false;
	this.hasBlurredOnce = false;
	setTimeout(() => { this.name1E.nativeElement.focus(); }, 100);
	//this.cdr.detectChanges();
}

async doDomain() {
	if (this.localOnly)
		return this.show_Password();
	this.progress = true;
	this.errorSt = null;
	const ret = await this.httpClient.post(this.global.SERVERURL + "/master/setup-check-cloud.json", "name=" + encodeURIComponent(this.name1.value) + "&shortname=" + encodeURIComponent(this.shortname1.value) + "&domain=" + encodeURIComponent(this.domain1.value), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise();
	this.global.consolelog(2, "Master domain", ret);
	if (ret["status"] === "success") {
		if (this.formDomain.controls.domain1.value != "") {
			const ret = await this.verifyDns(this.formDomain.controls.domain1.value);
			if (ret)
				this.show_Password();
		} else
			this.show_Password();
	} else {
		this.errorSt = "";
		if (ret["name"] === "taken")
			this.errorSt += this.name1.value + " is not available ; ";
		if (ret["shortname"] === "taken")
			this.errorSt += this.shortname1.value + " is not available ; ";
		if (ret["domain"] === "taken")
			this.errorSt += this.domain1.value + " is not available ; ";
		this.errorSt = this.errorSt.replace(/ ; $/, ". <a href='https://maxi.cloud/delete' target='_blank' class='underline'>Delete</a> first if needed.");
	}
	this.progress = false;
}

show_Password() {
	this.showDomain = false;
	this.showPassword = true;
	this.showWiFi = false;
	setTimeout(() => { this.displayname2E.nativeElement.focus(); }, 100);
	this.hasBlurredOnce = false;
	this.cdr.detectChanges();
}

async doPassword() {
	if (this.localOnly)
		return this.show_WiFi();
	this.progress = true;
	this.errorSt = null;
	const ret = await this.httpClient.post(this.global.SERVERURL + "/master/setup-check-email.json", "email=" + encodeURIComponent(this.email2.value), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise();
	this.global.consolelog(2, "Master password", ret);
	if (ret["status"] !== "success")
		this.errorSt = this.email2.value + " is already in use. <a href='https://maxi.cloud/delete' target='_blank' class='underline'>Delete</a> first if needed.";
	else {
		if (this.server != "")
			this.doWiFi();
		else
			this.show_WiFi();
	}
	this.progress = false;
}

show_WiFi() {
	this.showDomain = false;
	this.showPassword = false;
	this.showWiFi = true;
	setTimeout(() => { this.ssid3E.nativeElement.focus(); }, 100);
	this.hasBlurredOnce = false;
	this.cdr.detectChanges();
}

async getCertificateNative(production, developer, name, shortname, domain) {
	return await Certificate.process(production, developer, name, shortname, domain);
}

async getCertificateRemote(production, developer, name, shortname, domain) {
	return await this.httpClient.post(this.global.SERVERURL + "/master/setup-get-certificate.json", "production=" + encodeURIComponent(production) + "&name=" + encodeURIComponent(name) + "&shortname=" + encodeURIComponent(shortname) + "&domain=" + encodeURIComponent(domain), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise() as any;
}

async doWiFi() {
	this.progress = true;
	this.errorSt = null;
	let ret1 = { fullChain:"", privateKey:"" };
	let ret2 = { ai:{ keys: { _server_:"" } }, frp:{}, info:{ cloudID:0 }, postfix:{} };
	if (!this.localOnly) {
		this.modalWaitMsg = "Retrieval of the https certificate:\nThis can take up to 30 seconds.";
		await this.modalWait.present();
		try {
			ret1 = await this.getCertificateRemote(this.production, this.global.developer, this.name1.value, this.shortname1.value, this.domain1.value);
			this.global.consolelog(2, "SETUP: Certificate", ret1);
			this.modalWaitMsg = "The https certificate has been acquired.\nSending to hardware now...";
		} catch(e) {}
		try {
			ret2 = await this.httpClient.post(this.global.SERVERURL + "/master/setup-create-cloud.json", "name=" + encodeURIComponent(this.name1.value) + "&shortname=" + encodeURIComponent(this.shortname1.value) + "&domain=" + encodeURIComponent(this.domain1.value) + "&email=" + encodeURIComponent(this.email2.value) + (this.server != "" ? "&server=" + encodeURIComponent(this.server) : ""), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise() as any;
			this.global.consolelog(2, "Master final", ret2);
		} catch(e) {}
	}
	const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
	const data = {
		a:"setup1",
		betterauth: {
			email: this.email2.value,
			name: this.displayname2.value,
			password: this.password2.value
		},
		_core_: {
			ai: {
				keys: {
					_server_: ret2.ai.keys._server_
				},
				routingModules: {
					_all_: "_server_"
				},
				routingPerModule: false
			},
			frp: ret2.frp,
			hardware: {
				disk: "",
				dongle: {
					noBuzzer: 0,
					rotation: 0,
					sleepKeepLed: 0
				},
				model: "",
				serial: "",
				timezone,
				wifi: {
					password: this.password3.value,
					ssid: this.ssid3.value
				}
			},
			info: {
				cloudID: ret2.info.cloudID,
				domain: this.localOnly ? "" : this.domain1.value,
				language: navigator.language.startsWith("fr") ? "fr" : "en",
				localOnly: this.localOnly,
				name: this.localOnly ? "local" : this.name1.value,
				setup: "none",
				shortname: this.localOnly ? "local" : this.shortname1.value
			},
			ipExtern: "",
			ipLocal: "",
			postfix: ret2.postfix,
			security: {
				adminSudo: false,
				autoLogin: true,
				includeTorrent: true,
				grantLocalPermission: true,
				newUserNeedsApproval: true,
				signInNotification: !this.localOnly,
				updateRemoteIP: !this.localOnly
			},
			server: this.server != "" ? this.server : ""
		},
		letsencrypt: {
			fullchain: ret1.fullChain,
			privatekey :ret1.privateKey
		}
	};
	this.global.consolelog(2, "SETUP: Sending to hardware:", data);
	if (this.server != "") {
		// Answers once the cloud VM has booted and received setup1: can take minutes
		this.modalWaitMsg = "Creation of your cloud:\nThis can take up to a minute.";
		let ret3 = null;
		try {
			ret3 = await this.httpClient.post(this.global.SERVERURL + "/master/setup-add-cloud.json", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise() as any;
		} catch(e) {}
		await this.modalWait.dismiss();
		await this.handleBleMessage({ a:"setup", success:ret3?.status === "success" ? 1 : 0 });
	} else if (this.global.connectedWS == 2)
		appSend(data);
	else if (this.ble.connectedBLE == 2)
		await this.ble.writeData(data);
	else
		alert("Hardware not connected");
	this.cdr.detectChanges();
}

}
