import { Component, ViewChildren, ViewChild, QueryList, ElementRef, ChangeDetectorRef, signal } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { FormGroup, Validators, FormBuilder } from '@angular/forms';
import { HttpClient } from '@angular/common/http';
import { Global } from '../env';

@Component({
	selector: 'app-delete',
	templateUrl: 'delete.page.html',
	standalone: false
})

export class Delete {
L(st) { return this.global.mytranslate(st); }
@ViewChild("name1E") name1E: ElementRef;
@ViewChild("email1E") email1E: ElementRef;
ready:boolean = false;
progress:boolean = false;
showSuccess = 0;
formDelete: FormGroup;
hasBlurredOnce: boolean = false;
errorSt = null;

constructor(public global: Global, private httpClient: HttpClient, private route: ActivatedRoute, private cdr: ChangeDetectorRef, private fb: FormBuilder) {
	this.route.queryParams.subscribe(params => this.queryInit(params));
	this.formDelete = fb.group({
		"name1": [ "", [ Validators.required, this.checkname1 ] ],
		"email1": [ "", [ Validators.required, Validators.email ] ]
	});
	this.init();
}

handleBlur(event, element) {
	const inputElement = event.target as HTMLInputElement;
	if (!this.hasBlurredOnce) {
		if (!inputElement.value)
			element.markAsUntouched();
		this.hasBlurredOnce = true;
	}
}

async queryInit(params) {
	if (params["token"]) {
		this.progress = true;
		let ret = null;
		try {
			ret = await this.httpClient.post(this.global.SERVERURL + "/master/delete.json", "token=" + encodeURIComponent(params["token"]), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise();
			this.global.consolelog(2, "Master delete: ", ret);
		} catch(e) { this.errorSt = e.error.message; }
		this.progress = false;
		if (ret != null)
			this.showSuccess = ret["status"] == "success" ? 2 : 1;
		else
			alert("An error has occured, nothing has been deleted.");
	}
}

async init() {
	this.ready = true;
	this.hasBlurredOnce = false;
	this.errorSt = null;
	setTimeout(() => { this.name1E.nativeElement.focus(); }, 100);
}

checkname1(group: FormGroup) {
	return /[a-z0-9]{4,20}$/i.test(group.value) ? null : {"invalid": true};
}

get name1() { return this.formDelete.get("name1"); }
get email1() { return this.formDelete.get("email1"); }

async doDelete() {
	this.progress = true;
	this.errorSt = null;
	let ret = null;
	try {
		ret = await this.httpClient.post(this.global.SERVERURL + "/master/delete.json", "name=" + encodeURIComponent(this.name1.value) + "&email=" + encodeURIComponent(this.email1.value), { headers:{ "content-type":"application/x-www-form-urlencoded" } }).toPromise();
		this.global.consolelog(2, "Master delete: ", ret);
	} catch(e) { this.errorSt = e.error.message; }
	this.progress = false;
	if (ret != null)
		this.showSuccess = ret["status"] == "success" ? 2 : 1;
	else
		alert("An error has occured, nothing has been deleted.");
}

}
