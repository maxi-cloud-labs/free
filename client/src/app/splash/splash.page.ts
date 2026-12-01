import { Component } from '@angular/core';
import { Router } from '@angular/router';
import { Global } from '../env';
import { BleService } from '../ble';
import { HttpClient } from '@angular/common/http';

@Component({
	selector: 'app-splash',
	templateUrl: 'splash.page.html',
	standalone: false
})

export class Splash {
L(st) { return this.global.mytranslate(st); }

constructor(public global: Global, private router: Router, private bleService: BleService, private httpClient: HttpClient) {
	this.forwardWhenReady();
}

async forwardWhenReady() {
	if (this.global.demo) {
		const data = { email:"leo.demo@gmail.com", password: "demodemo" };
		const ret = await this.httpClient.post("/_app_/auth/sign-in/email", JSON.stringify(data), {headers:{"content-type": "application/json"}}).toPromise();
		this.global.consolelog(2, "Auth sign-in/email: ", ret);
		await this.global.getSession();
	}
	if (this.global.activateUrl === undefined || this.global.activateUrl == "/splash")
		this.global.activateUrl = "/";
	let count = 20;
	while (this.global.session === undefined && count-- > 0)
		await this.global.sleepms(100);
	if (this.global.session && ["/", "/app"].includes(this.global.activateUrl.split("?")[0])) {
		count = 40;
		while (this.global.modulesData.length == 0 && count-- > 0)
			await this.global.sleepms(100);
	}
	this.global.splashDone = true;
	this.router.navigateByUrl(this.global.session != null ? this.global.activateUrl : "/login");
}

}
