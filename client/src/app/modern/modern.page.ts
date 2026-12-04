import { Component, ViewChild, ElementRef, ChangeDetectorRef, HostListener } from '@angular/core';
import { Pipe, PipeTransform } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { HttpClient } from '@angular/common/http';
import { Global } from '../env';
import { Categories, CategoriesOrg } from '../myinterface';
import { BleService } from '../ble';

@Component({
	selector: 'app-modern',
	templateUrl: './modern.page.html',
	standalone: false
})

export class Modern {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }
LK(st) { return this.global.mytranslateK(st); }
LMT(st) { return this.global.mytranslateMT(st); }
LMD(st) { return this.global.mytranslateMD(st); }
@ViewChild("modernbar") modernbar: any;
cardIdCur = 0;
cardConfig;
cards = this.global.modulesData;
CategoriesVisible = {};
CategoriesVisibleAll = true;

constructor(public global: Global, private cdr: ChangeDetectorRef, private httpClient: HttpClient, private route: ActivatedRoute, public ble: BleService) {
	global.refreshUI.subscribe(event => {
		if (event === "onlybar")
			this.modernbar.refresh();
		else if (event === "refresh")
			this.cdr.detectChanges();
		else if (event === "reset") {
			if (this.modernbar.searchTerm != "" || this.modernbar.category != "All") {
				this.modernbar.searchTerm = "";
				this.modernbar.category = "All";
				this.modernbar.filterCards();
				this.cdr.detectChanges();
			}
		}
		else if (event === "modules") {
			this.modernbar.filterCards();
			this.cdr.detectChanges();
		}
	});
	global.sidebarFilterType = "";
}

paramInit(params) {
	this.CategoriesVisibleAll = true;
	if (params["category"]) {
		if (CategoriesOrg[params["category"]]) {
			this.CategoriesVisible = {};
				CategoriesOrg[params["category"]].categories.forEach((name) => {
					this.CategoriesVisible[name] = { name:name, color:Categories[name].color, categories:[name] };
				});
			this.CategoriesVisibleAll = false;
		}
		if (Categories[params["category"]]) {
			this.CategoriesVisible = {};
			const name = params["category"];
			this.CategoriesVisible[params["category"]] = { name:name, color:Categories[name].color, categories:[name] };
			this.CategoriesVisibleAll = false;
		}
	} else
		this.CategoriesVisible = CategoriesOrg;
	this.helperShown = this.CategoriesVisibleAll;
	this.heroInit(params);
	this.trendingInit();
	this.cdr.detectChanges();
}

async ngOnInit() {
	if (this.global.session.user.role == "admin" && this.global.session._core_.info.setup == "done1" && await this.global.presentQuestion("First-time setup", "Do you want to do the first-time setup of all modules?", "This takes around 5 minutes during which the system will be extremelly busy. After that, you will be able to use all the modules instantaneously.\nAlternatively, you can disregard this setup. You can either launch it later, meanwhile each module will be automatically set up during first use.", "firsttimesetup"))
		this.global.setup2Start(true);
	this.route.queryParams.subscribe((params) => { this.paramInit(params); } );
}

helperShown = true;
helperAsked = false;
helperBusy = false;
helperRequestId = 0;
helperQuery;
helperAnswer = "";
helperResults = [];
helperMessages: { role:string; content:string }[] = [];
helper2Abort?: AbortController;

helperReset() {
	this.helperAsked = false;
	this.helperMessages = [];
	this.heroInit({});
}

helperKey(e: Event, el: HTMLTextAreaElement) {
	const event = e as KeyboardEvent;
	if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
		event.preventDefault();
		const value = el.value.trim();
		if (!value || this.helperBusy)
			return;
		el.value = "";
		void this.helperSend(value);
	}
}

async helperSend(query: string) {
	this.helperQuery = query.trim();
	this.helperAsked = true;
	this.helperBusy = true;
	this.helperAnswer = "";
	this.helperResults = [];
	const requestId = ++this.helperRequestId;
	const messages = [...this.helperMessages.slice(-8), { role:"user", content:this.helperQuery }];
	const data = { messages };
	try {
		const token = this.global.session.sessionID;
		const ret = await this.httpClient.post(this.global.SERVERURL + "/master/helper.json", JSON.stringify(data), { headers:{ "Content-Type": "application/json", "Authorization": "Bearer " + token } }).toPromise();
		if (requestId != this.helperRequestId)
			return;
		this.helperResults = ret["apps"].map(name => this.cards[this.global.modulesDataFindId(name)]);
		this.heroInit({ app:this.helperResults.map(item => item.module) });
		this.helperAnswer = ret["answer"];
	} catch (err) {
		console.error("App Finder failed:", err);
		if (requestId !== this.helperRequestId)
			return;
		this.helperResults = this.helperSearchFallback(query);
		this.heroInit({ app:this.helperResults.map(item => item.module) });
		this.helperAnswer = "I found those apps.";
	} finally {
		this.helperBusy = false;
		this.helperMessages = [...messages, { role:"assistant", content:JSON.stringify({ apps:this.helperResults.map(c => c.module), answer:this.helperAnswer }) }];
		this.cdr.detectChanges();
	}
}

helper2PreviewAnswer(raw: string): string {
	const match = /"answer"\s*:\s*"/.exec(raw);
	if (!match)
		return "";
	const start = match.index + match[0].length;
	let end = start;
	while (end < raw.length) {
		if (raw[end] === "\\") {
			if (end + 1 >= raw.length)
				break;
			if (raw[end + 1] === "u") {
				if (!/^[0-9a-f]{4}$/i.test(raw.slice(end + 2, end + 6)))
					break;
				end += 6;
				continue;
			}
			end += 2;
			continue;
		}
		if (raw[end] === '"')
			break;
		end++;
	}
	try {
		return JSON.parse('"' + raw.slice(start, end) + '"');
	} catch {
		return "";
	}
}

helper2PreviewApps(raw: string): string[] {
	const match = /"apps"\s*:\s*\[/.exec(raw);
	if (!match)
		return [];
	const apps: string[] = [];
	let pos = match.index + match[0].length;
	while (pos < raw.length) {
		while (pos < raw.length && /[\s,]/.test(raw[pos]))
			pos++;
		if (raw[pos] !== '"')
			break;
		const start = pos++;
		while (pos < raw.length) {
			if (raw[pos] === "\\") {
				pos += 2;
				continue;
			}
			if (raw[pos] === '"')
				break;
			pos++;
		}
		if (pos >= raw.length)
			break;
		try {
			apps.push(JSON.parse(raw.slice(start, ++pos)));
		} catch {
			break;
		}
	}
	return apps;
}

async helper2Send(query: string) {
	this.helper2Abort?.abort();
	this.helperQuery = query.trim();
	this.helperAsked = true;
	this.helperBusy = true;
	this.helperAnswer = "";
	this.helperResults = [];
	const requestId = ++this.helperRequestId;
	const messages = [...this.helperMessages.slice(-8), { role:"user", content:this.helperQuery }];
	const abort = new AbortController();
	this.helper2Abort = abort;
	const applyApps = (apps: string[]) => {
		this.helperResults = apps.map(name => this.cards[this.global.modulesDataFindId(name)]).filter(Boolean);
		this.heroInit({ app:this.helperResults.map(item => item.module) });
	};
	const applyResult = (ret: { apps:string[]; answer:string }) => {
		applyApps(ret.apps);
		this.helperAnswer = ret.answer;
		this.cdr.detectChanges();
	};
	try {
		const response = await fetch(this.global.SERVERURL + "/master/helper2.json", { method:"POST", headers:{ "Content-Type":"application/json", "Authorization":"Bearer " + this.global.session.sessionID }, body:JSON.stringify({ messages }), signal:abort.signal});
		if (!response.ok)
			throw new Error("HTTP " + response.status);
		if (requestId != this.helperRequestId)
			return;
		const contentType = response.headers.get("Content-Type") || "";
		if (!contentType.includes("application/x-ndjson")) {
			const ret = await response.json();
			if (requestId != this.helperRequestId)
				return;
			if (!Array.isArray(ret.apps) || typeof ret.answer !== "string")
				throw new Error("Invalid response");
			applyResult(ret);
		} else {
			if (!response.body)
				throw new Error("Missing response body");
			const reader = response.body.getReader();
			const decoder = new TextDecoder();
			let buffer = "";
			let raw = "";
			let completed = false;
			let lastApps: string[] = [];
			const processLine = (line: string) => {
				if (!line.trim() || requestId != this.helperRequestId)
					return;
				const event = JSON.parse(line);
				if (event.type === "error")
					throw new Error(event.message || "AI generation failed");
				if (event.type === "delta" || event.type === "reset") {
					raw = event.type === "reset" ? (event.text || "") : raw + (event.text || "");
					const apps = this.helper2PreviewApps(raw);
					if (apps.length !== lastApps.length || apps.some((name, i) => name !== lastApps[i])) {
						lastApps = apps;
						applyApps(apps);
					}
					this.helperAnswer = this.helper2PreviewAnswer(raw);
					this.cdr.detectChanges();
				} else if (event.type === "done") {
					if (!Array.isArray(event.apps) || typeof event.answer !== "string")
						throw new Error("Invalid result");
					applyResult(event);
					completed = true;
				}
			};
			while (true) {
				const { value, done } = await reader.read();
				if (done)
					break;
				buffer += decoder.decode(value, { stream:true });
				let pos: number;
				while ((pos = buffer.indexOf("\n")) !== -1) {
					processLine(buffer.slice(0, pos));
					buffer = buffer.slice(pos + 1);
				}
			}
			buffer += decoder.decode();
			if (buffer.trim())
				processLine(buffer);
			if (!completed)
				throw new Error("Streaming response ended early");
		}
	} catch (err) {
		if (requestId != this.helperRequestId)
			return;
		console.error("App Finder failed:", err);
		this.helperResults = this.helperSearchFallback(query);
		this.heroInit({ app:this.helperResults.map(item => item.module) });
		this.helperAnswer = "I found those apps.";
	} finally {
		abort.abort();
		if (requestId === this.helperRequestId) {
			this.helperBusy = false;
			this.helper2Abort = undefined;
			this.helperMessages = [...messages, {
				role:"assistant",
				content:JSON.stringify({
					apps:this.helperResults.map(c => c.module),
					answer:this.helperAnswer
				})
			}];
			this.cdr.detectChanges();
		}
	}
}

helperSearchFallback(q: string) {
	const norm = (s: any) => String(s ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
	const stop = new Set(["the","and","for","with","that","this","want","need","use","app","apps","can","how","from","into","have","like","some","get","make","find","you","your","are","any","which","what","who","about","something","tool","please"]);
	const stem = (t: string) => (t.length > 4 ? t.replace(/(ing|ed|es|s)$/, "") : t);
	const tokens = norm(q).split(/[^a-z0-9]+/).filter(t => t.length > 2 && !stop.has(t)).map(stem);
	if (!tokens.length)
		return [];
	return this.cards.map((c) => {
		const fields: [string, number][] = [
			[norm(this.LMT(c.title)), 4],
			[norm(c.module), 4],
			[norm((c.keywords ?? []).join(" ")), 3],
			[norm(c.proprietary), 3],
			[norm(c.category), 2],
			[norm(this.LMD(c.description)), 1]
		];
		let score = 0;
		for (const t of tokens)
			for (const [text, w] of fields)
				if (text.includes(t))
					score += w;
		return { ...c, score };
	}).filter(x => x.score > 0).sort((a, b) => b.score - a.score || (b.githubStars ?? 0) - (a.githubStars ?? 0)).slice(0, 3);
}

heroIdx = 0;
heroPaused = false;
heroCards = [];
heroProgressKey = 0;

heroProgressTrack(_index, key) {
	return key;
}

heroKey(e, d) {
    const t = e.target as HTMLElement;
    if (/^(INPUT|TEXTAREA|SELECT)$/.test(t?.tagName) || t?.isContentEditable)
        return;
    this.heroStep(d);
}

heroStep(d) {
    const n = this.heroCards.length;
    this.heroIdx = (this.heroIdx + d + n) % n;
    this.heroProgressKey ^= 1;
    this.heroPaused = false;
    this.cdr.detectChanges();
}

heroInit(params) {
	const editorPick = {
		all: ["openclaw", "openwebui", "searxng", "homeassistant", "jellyfin", "stirlingpdf", "mastodon", "ollama", "dify", "excalidraw", "immich", "syncthing", "gitea"],
		extended: ["appsmith", "automatisch", "betterauth", "bookstack", "bugzilla", "croodle", "cyberchef", "firecracker", "fscrypt", "imagemagick", "ittools", "jellyfin", "librephotos", "limesurvey", "mastodon", "mysql", "n8n", "navidrome", "ollama", "openclaw", "openproject", "outline", "pihole", "podman", "portainer", "postfix", "promptfoo", "searxng", "signoz", "stremio", "tabby", "vllm", "webtrees", "wget", "wireguard", "ytdlsub", "zola"],
		AI: ["openclaw", "ollama", "dify", "openwebui", "comfyui", "anythingllm", "khoj"],
		Work: ["excalidraw", "stirlingpdf", "affine", "joplin", "paperlessngx", "outline", "jitsimeet"],
		Entertainment: ["immich", "homeassistant", "jellyfin", "qbittorrent", "searxng", "actualbudget", "navidrome"],
		Infrastructure: ["uptimekuma", "syncthing", "vaultwarden", "pihole", "ntfy", "homepage", "convertx"],
		Development: ["gitea", "appsmith", "swaggerui", "shields", "adminer", "sqliteweb", "pgadmin4"]
	}
	if (params["e"] == "")
		this.heroCards = editorPick["extended"].map(hero => this.cards.find(c => c.module === hero)).filter(Boolean);
	else if (params["category"]) {
		if (editorPick[params["category"]])
			this.heroCards = editorPick[params["category"]].map(hero => this.cards.find(c => c.module === hero)).filter(Boolean);
		else
			this.heroCards = this.cards.filter(c => c.web && params["category"] == c.category).sort((a, b) => (b.githubStars ?? 0) - (a.githubStars ?? 0)).slice(0, 7);
	} else if (params["app"]) {
		let papp = params["app"];
		if (typeof(params["app"]) == "string")
			papp = [params["app"].toLowerCase()];
		this.heroCards = papp.map(module => this.cards.find(c => c.module === module)).filter(Boolean);
	} else
		this.heroCards = editorPick["all"].map(hero => this.cards.find(c => c.module === hero)).filter(Boolean);
	this.heroIdx = 0;
	this.heroProgressKey = 0;
	this.heroPaused = false;
}

heroSelect(i) {
    this.heroIdx = i;
    this.heroProgressKey ^= 1;
    this.heroPaused = false;
    this.cdr.detectChanges();
}

trendingCards = [];
recommendedCards = [];
recommendedShownCards;
recommendedIdx = 0;
recommendedNbScreen = 8;
recommendedNbPerScreen = 5;

recommendedStep(d) {
	const n = this.recommendedCards.length;
	this.recommendedIdx = (this.recommendedIdx + d * this.recommendedNbPerScreen) % n;
	if (this.recommendedIdx < 0)
		this.recommendedIdx = n - 1;
	this.recommendedIdx = Math.floor(this.recommendedIdx / this.recommendedNbPerScreen) * this.recommendedNbPerScreen;
	this.recommendedShownCards = this.trendingCards.slice(this.recommendedIdx, this.recommendedIdx + this.recommendedNbPerScreen);
	this.cdr.detectChanges();
}

trendingInit() {
	this.trendingCards = this.cards.filter(c => c.web && (c.recommended || c.githubStars > 50000)).sort((a, b) => (b.githubStars ?? 0) - (a.githubStars ?? 0));
	this.recommendedCards = this.trendingCards.slice(0, this.recommendedNbPerScreen * this.recommendedNbScreen);
	this.recommendedShownCards = this.recommendedCards.slice(this.recommendedIdx, this.recommendedIdx + this.recommendedNbPerScreen);
}

floor(a) {
	return Math.floor(a);
}

ceil(a) {
	return Math.ceil(a);
}

}

@Pipe({
  name: "filterByCategories",
  standalone: false
})
export class FilterByCategoriesPipe implements PipeTransform {
transform(cards: any[], categories: string[], sortBy: string): any[] {
	const categorySet = new Set(categories);
	const filtered = cards.filter(card => categorySet.has(card.category));
	if (sortBy === "azn")
		return filtered.sort((a, b) => a.module.localeCompare(b.module));
	if (sortBy === "zan")
		return filtered.sort((a, b) => b.module.localeCompare(a.module));
	if (sortBy === "azt")
		return filtered.sort((a, b) => a.title.localeCompare(b.title));
	if (sortBy === "zat")
		return filtered.sort((a, b) => b.title.localeCompare(a.title));
	if (sortBy ===  "stars")
		return filtered.sort((a, b) => b.githubStars - a.githubStars);
	return filtered;
}

}
