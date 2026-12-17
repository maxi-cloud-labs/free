import { Component, ChangeDetectorRef, HostListener } from '@angular/core';
import { Global } from '../env';
import { HttpClient } from '@angular/common/http';

// A credential is identified by the aiProxy name used in modulesdefault.json (e.g. "Anthropic" for the API key, "Claude" for the subscription)
interface AICredential {
	id: string;
	label: string;
	placeholder: string;
}

interface AIProvider {
	name: string;
	apikey?: AICredential;
	subscription?: AICredential;
}

@Component({
	selector: 'app-ai',
	templateUrl: './ai.page.html',
	standalone: false
})

export class AI {
L(st) { return this.global.mytranslate(st); }
LMT(st) { return this.global.mytranslateMT(st); }
tabs = [
	{ id:"keys", label:"Keys", icon:"key-outline" },
	{ id:"routing", label:"Routing", icon:"trail-sign-outline" }
];
activeTab = "keys";
providers: AIProvider[] = [
	{ name:"Anthropic (Claude)", apikey:{ id:"Anthropic", label:"Anthropic API", placeholder:"sk-ant-api..." }, subscription:{ id:"Claude", label:"Claude Pro / Max", placeholder:"sk-ant-oat..." } },
	{ name:"OpenAI (ChatGPT)", apikey:{ id:"OpenAI", label:"OpenAI API", placeholder:"sk-..." }, subscription:{ id:"Codex", label:"ChatGPT Plus / Pro (Codex)", placeholder:"" } },
	{ name:"Google (Gemini)", apikey:{ id:"Google", label:"Gemini API", placeholder:"AIza..." } },
	{ name:"Mistral (Le Chat)", apikey:{ id:"Mistral", label:"Mistral API", placeholder:"" } },
	{ name:"xAI (Grok)", apikey:{ id:"xAI", label:"xAI API", placeholder:"xai-..." } },
	{ name:"DeepSeek", apikey:{ id:"DeepSeek", label:"DeepSeek API", placeholder:"sk-..." } }
];
keys: Record<string, string> = {};
routing: Record<string, string> = {};
remaining = "";
dSave: boolean = true;

constructor(public global: Global, private cdr: ChangeDetectorRef, private httpClient: HttpClient) {
	global.refreshUI.subscribe(event => {
		this.cdr.detectChanges();
	});
	this.load();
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
}

// Modules prepared by Global.modulesDataPrepare() that can be routed through the AI proxy
aiModules() {
	return this.global.modulesData.filter(m => Array.isArray(m.aiProxy) && m.aiProxy.length > 0);
}

proxyLabel(id: string) {
	if (id == "mAxI")
		return "mAxI.cloud";
	for (const p of this.providers) {
		if (p.apikey?.id == id)
			return p.name + " - " + this.L("API key");
		if (p.subscription?.id == id)
			return p.name + " - " + this.L("Subscription");
	}
	return id;
}

// mAxI.cloud needs no key, the others are only selectable once a key is set
proxyAvailable(id: string) {
	return id == "mAxI" || (this.keys[id] ?? "") != "";
}

routeOf(m) {
	const r = this.routing[m.module];
	return m.aiProxy.includes(r) && this.proxyAvailable(r) ? r : m.aiProxy.includes("mAxI") ? "mAxI" : m.aiProxy[0];
}

async load() {
	try {
		const ret = await this.httpClient.get("/_app_/auth/settings/ai", { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/ai: ", ret);
		this.keys = ret?.["keys"] ?? {};
		this.routing = ret?.["routing"] ?? {};
		this.remaining = ret?.["remaining"] ?? "";
	} catch(e) {}
}

async save() {
	const routing = {};
	this.aiModules().forEach(m => routing[m.module] = this.routeOf(m));
	const data = { keys:this.keys, routing };
	try {
		const ret = await this.httpClient.post("/_app_/auth/settings/ai-save", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
		this.global.consolelog(2, "Auth settings/ai-save: ", ret);
		if (ret?.["status"] == "success") {
			this.routing = routing;
			this.dSave = true;
			this.global.presentToast(this.L("AI settings have been saved."));
		} else
			this.global.presentToast(this.L("AI settings could not be saved."), "error");
	} catch(e) {
		this.global.presentToast(this.L("AI settings could not be saved."), "error");
	}
}

}
