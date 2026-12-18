import { Component, ViewChild, ElementRef, ChangeDetectorRef, ChangeDetectionStrategy, HostListener } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { IonModal } from '@ionic/angular';
import { JoyrideService } from 'ngx-joyride';
import { HttpClient } from '@angular/common/http';
import { DomSanitizer, SafeResourceUrl } from '@angular/platform-browser';
import { Global } from '../env';
import { CategoriesBar } from '../myinterface';

@Component({
	selector: 'app-classic',
	templateUrl: './classic.page.html',
	changeDetection: ChangeDetectionStrategy.OnPush,
	standalone: false
})

export class Classic {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }
LK(st) { return this.global.mytranslateK(st); }
LMT(st) { return this.global.mytranslateMT(st); }
LMD(st) { return this.global.mytranslateMD(st); }
@ViewChild("modalModuleInfo") modalModuleInfo: IonModal;
@ViewChild("modalModuleSettings") modalModuleSettings: IonModal;
@ViewChild("modalTerminal") modalTerminal: IonModal;
@ViewChild("searchTermE") searchTermE: ElementRef;
searchTerm: string = "";
cardIdCur = 0;
cardConfig = null;
cardConfigFields: any[] = []; // [{ key, value, secret }]
cardConfigShow: any = {}; // key -> password visible
cardConfigJson = false;
settingsOpen = false;
iframeUrl: SafeResourceUrl;
infoHover = null;
infoHoverEl = null;
hoverDevice = window.matchMedia("(hover: hover)").matches;
cards = this.global.modulesData;
filteredCards;
filteredGithubStars;
sortProperty: string = "module";
sortDirection = { module:"asc", name:"asc", title:"asc", category:"asc" };
category: string = "All";
presentation: string = "cards";
showDetails: boolean = false;
showWeb: boolean = true;
showTerminal: boolean = false;
CategoriesBar = CategoriesBar;

constructor(public global: Global, private cdr: ChangeDetectorRef, private httpClient: HttpClient, private joyrideService: JoyrideService, private route: ActivatedRoute, private router: Router, private sanitizer: DomSanitizer) {
	global.refreshUI.subscribe(event => {
		if (event === "refresh")
			this.cdr.detectChanges();
		else if (event === "modules") {
			this.filterCards();
			this.cdr.detectChanges();
		}
	});
	const data1 = localStorage.getItem("sortPropertyClassic");
	if (data1)
		this.sortProperty = data1;
	const data2 = localStorage.getItem("sortDirectionClassic");
	if (data2)
		this.sortDirection = { ...this.sortDirection, ...JSON.parse(data2) };
	this.filterCards();
}

ngAfterViewInit() {
	this.parseQuery();
}

parseQuery() {
	const sub = this.route.queryParams.subscribe(async (params) => {
		if (!this.cards || this.cards.length === 0) {
			setTimeout(() => { this.parseQuery(); }, 1000);
			return;
		}
	});
}

// Ctrl-F: modernbar shows the toast and focuses its own input, then the page input takes the focus
private lastCtrlFPressTimestamp: number = 0;
@HostListener("document:keydown", ["$event"]) handleKeyboardEvent(event: KeyboardEvent) {
	const isCtrlF = (event.ctrlKey || event.metaKey) && event.key === "f";
	if (isCtrlF) {
		const currentTime = Date.now();
		if (currentTime - this.lastCtrlFPressTimestamp < 5000) {
			this.lastCtrlFPressTimestamp = 0;
			setTimeout(() => this.searchTermE?.nativeElement.blur(), 0);
		} else {
			this.lastCtrlFPressTimestamp = currentTime;
			setTimeout(() => this.searchTermE?.nativeElement.focus(), 0);
		}
		return;
	}
	if (event.key === "Escape")
		this.closeInfo();
	this.cardConfigKeydown(event);
}

validation(input, isFinalized, tokens, keywords) {
	return tokens.every((token, index) => {
		const isLastToken = index === tokens.length - 1;
		const isQuoted = input.includes(`"${token}"`);
		return keywords.some(kw => {
			if (isQuoted || !isLastToken || isFinalized)
				return kw === token || kw.split(" ").some(word => word === token);
			return kw.split(" ").some(word => word.startsWith(token));
		});
	});
}

categoryMatch(card) {
	if (this.category == "All")
		return true;
	else if (this.category == "Recommended")
		return card.recommended;
	else if (this.category == "Tag")
		return this.global.settings.tags.includes(card.module);
	else
		return card.category.includes(this.category);
}

// Search, web/terminal and category filters combined; while typing, a filter hiding all matches is relaxed
filterCards(typing = false) {
	const input = this.searchTerm.toLowerCase();
	const isFinalized = input.endsWith(" ");
	const tokens = [...input.matchAll(/"([^"]+)"|(\S+)/g)].map(m => m[1] || m[2]);
	let hiddenWeb = false, hiddenTerminal = false, hiddenCategory = false;
	this.filteredCards = this.cards.filter(card => {
		if (tokens.length && !this.validation(input, isFinalized, tokens, card.hayStack))
			return false;
		const typeOk = card.web ? this.showWeb : this.showTerminal;
		const categoryOk = this.categoryMatch(card);
		if (!typeOk && card.web)
			hiddenWeb = true;
		if (!typeOk && !card.web)
			hiddenTerminal = true;
		if (!categoryOk)
			hiddenCategory = true;
		return typeOk && categoryOk;
	});
	if (typing && tokens.length && this.filteredCards.length == 0 && (hiddenWeb || hiddenTerminal || hiddenCategory)) {
		if (hiddenWeb)
			this.showWeb = true;
		if (hiddenTerminal)
			this.showTerminal = true;
		if (hiddenCategory)
			this.category = "All";
		this.filterCards();
		return;
	}
	this.filteredGithubStars = Object.values(this.filteredCards).reduce((sum, card) => { return sum + (card["githubStars"] ?? 0); }, 0);
	this.sortCards();
}

searchEnter() {
	if (this.filteredCards.length == 1)
		this.router.navigate(["/app"], { queryParams: { name: this.filteredCards[0].module } });
}

filterCategory(c) {
	this.category =  this.category == c.value.name ? "All" : c.value.name;
	this.filterCards();
}

sortCards() {
	this.filteredCards.sort((a, b) => {
		const aValue = a[this.sortProperty];
		const bValue = b[this.sortProperty];
		return this.sortDirection[this.sortProperty] === "asc" ? aValue.localeCompare(bValue) : bValue.localeCompare(aValue);
	});
}

toggleSortDirection(p) {
	if (this.sortProperty == p)
		this.sortDirection[this.sortProperty] = this.sortDirection[this.sortProperty] === "asc" ? "desc" : "asc";
	this.sortProperty = p;
	this.sortCards();
	localStorage.setItem("sortPropertyClassic", this.sortProperty);
	localStorage.setItem("sortDirectionClassic", JSON.stringify(this.sortDirection));
}

tag(m) {
	this.cards[this.global.modulesDataFindId(m)]["tag"] = !this.cards[this.global.modulesDataFindId(m)]["tag"];
	this.global.settings.tags = this.cards.filter(card => card.tag === true).map(card => card.module);//.join("|");
	this.global.settingsSave();
	if (this.category == "Tag")
		this.filterCards();
}

firstWords(st) {
	const words = st.split(" ");
	return words.slice(0, -1).join(" ");
}

lastWord(st) {
	const words = st.split(" ");
	return words[words.length - 1];
}

moduleHref(card) {
	return card.web ? card.link : ("/m/ssh/access?" + card.cmds[0]);
}

async openModuleClick(event, identifier:number|string) {
	let id = identifier;
	if (typeof identifier == "string")
		id = this.global.modulesDataFindId(identifier);
	const isShiftOrControl = event.shiftKey || event.ctrlKey || event.metaKey;
	if ( (!this.global.demo && this.global.modulesData[id].web == false) || (!this.global.demo && !isShiftOrControl && (this.global.modulesData[id].module == "webssh2" || this.global.modulesData[id].module == "wetty")) ) {
		event.preventDefault();
		const url = (this.global.modulesData[id].module == "webssh2" || this.global.modulesData[id].module == "wetty") ? this.global.modulesData[id].module : ("ssh/access?" + this.global.modulesData[id].cmds[0]);
		this.iframeUrl = this.sanitizer.bypassSecurityTrustResourceUrl("/m/" + url);
		await this.modalModuleInfo.dismiss();
		await this.modalModuleSettings.dismiss();
		await this.modalTerminal.present();
		return;
	}
	this.global.openModuleClick(event, id);
}

closeTerminal() {
	this.modalTerminal.dismiss();
}

async info(module) {
	this.closeInfo();
	this.cardIdCur = this.global.modulesDataFindId(module);
	await this.modalModuleInfo.present();
}

closeModuleInfo() {
	this.modalModuleInfo.dismiss();
}

async settings(module) {
	this.closeInfo();
	this.cardIdCur = this.global.modulesDataFindId(module);
	this.cardConfig = null;
	this.cardConfigFields = [];
	this.cardConfigShow = {};
	this.cardConfigJson = false;
	if (this.cards[this.cardIdCur].config)
		await this.config();
	this.settingsOpen = true;
	await this.modalModuleSettings.present();
	this.cdr.detectChanges();
}

async config() {
	const data = { module:this.global.modulesData[this.cardIdCur].module };
	let ret: any = null;
	try {
		ret = await this.httpClient.post("/_app_/auth/module/config", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	} catch (err) {
		console.error("Module config load failed:", err);
	}
	this.global.consolelog(2, "Auth module-config: ", ret);
	if (ret && typeof ret == "object" && ret.status !== "error") {
		this.cardConfig = ret;
		this.cardConfigFlatten(ret, "");
	}
}

closeModuleSettings() {
	this.modalModuleSettings.dismiss();
}

// Nested objects become dotted keys; arrays and scalars are shown as a single value
cardConfigFlatten(obj, prefix: string) {
	for (const key of Object.keys(obj)) {
		const value = obj[key];
		const path = prefix ? prefix + "." + key : key;
		if (value && typeof value == "object" && !Array.isArray(value))
			this.cardConfigFlatten(value, path);
		else
			this.cardConfigFields.push({ key:path, value:typeof value == "string" ? value : JSON.stringify(value), secret:/password/i.test(key) });
	}
}

// Top-level username (or email) and password of the module config, used by the copy shortcuts and buttons
get cardConfigLogin(): any {
	const c = this.cardConfig;
	if (!c || typeof c != "object")
		return null;
	if (typeof c.username == "string" && c.username != "")
		return { key:"username", value:c.username };
	if (typeof c.email == "string" && c.email != "")
		return { key:"email", value:c.email };
	return null;
}

get cardConfigPassword(): string {
	const p = this.cardConfig?.password;
	return typeof p == "string" ? p : "";
}

async cardConfigCopy(what: string) {
	let value = "", msg = "";
	if (what == "password") {
		value = this.cardConfigPassword;
		msg = "Password copied to clipboard";
	} else if (this.cardConfigLogin) {
		value = this.cardConfigLogin.value;
		msg = this.cardConfigLogin.key == "email" ? "Email copied to clipboard" : "Username copied to clipboard";
	}
	if (value == "")
		return;
	try {
		await navigator.clipboard.writeText(value);
		this.global.presentToast(this.L(msg), "success", { positionClass:"toast-top-right", timeOut:2000, progressBar:false, closeButton:false });
	} catch (err) {
		console.error("Clipboard write failed:", err);
	}
}

// While the settings popup is open: Ctrl-B copies the username (or email), Ctrl-C the password, unless the user is typing or has selected text
cardConfigKeydown(event: KeyboardEvent) {
	if (!this.settingsOpen || !(event.ctrlKey || event.metaKey) || event.altKey || event.shiftKey)
		return;
	const k = event.key.toLowerCase();
	if (k != "b" && k != "c")
		return;
	const el: any = event.target;
	if (el && (el.isContentEditable || el.tagName == "TEXTAREA" || el.tagName == "SELECT" || (el.tagName == "INPUT" && !el.readOnly)))
		return;
	if (el?.tagName == "INPUT" && el.selectionStart !== el.selectionEnd)
		return;
	if (window.getSelection()?.toString())
		return;
	if (k == "b" ? !this.cardConfigLogin : !this.cardConfigPassword)
		return;
	event.preventDefault();
	this.cardConfigCopy(k == "b" ? "login" : "password");
}

// Table info overlay, same as the controls page
@HostListener("document:click", ["$event"]) documentClick(event:Event) {
	if (!this.infoHoverEl?.contains(event.target as Node))
		this.closeInfo();
}

@HostListener("window:resize") closeInfo() {
	this.infoHover = null;
	this.infoHoverEl = null;
}

// Overlay is fixed (the table container clips), placed below the icon or above when no room
showInfo(event:Event, card) {
	const el = event.currentTarget as HTMLElement;
	const r = el.getBoundingClientRect();
	const w = Math.min(320, window.innerWidth - 16);
	const x = Math.min(Math.max(8, r.left + r.width / 2 - w / 2), window.innerWidth - w - 8);
	const below = r.bottom + 200 < window.innerHeight;
	this.infoHover = { card:card, w:w, x:x, top:below ? r.bottom + 8 : null, bottom:below ? null : window.innerHeight - r.top + 8 };
	this.infoHoverEl = el;
}

// Touch: tap toggles. Mouse: hover shows
clickInfo(event:Event, card) {
	event.stopPropagation();
	if (this.infoHoverEl === event.currentTarget && !this.hoverDevice)
		this.closeInfo();
	else
		this.showInfo(event, card);
}

hoverInfo(event:Event, card) {
	if (this.hoverDevice)
		this.showInfo(event, card);
}

leaveInfo() {
	if (this.hoverDevice)
		this.closeInfo();
}

ngOnInit() {
	if (!this.global.settings.welcomeTourShown && !this.global.developer) {
		setTimeout(() => {
			if (!this.global.settings.welcomeTourShown) {
				const steps = ["anchor1", "anchor2", "anchor3", "anchor4", "anchor5", "anchor6", "anchor7", "anchor8", "anchor9", "anchor10"];
				this.joyrideService.startTour({ steps }).subscribe( (step) => {}, (error) => {}, () => { setTimeout(() => {
					this.veryReady();
					this.global.settings.welcomeTourShown = true;
					this.global.settingsSave();
				}, 1000) } );
			}
		}, 1000);
	} else
		this.veryReady();
}

async veryReady() {
	if (this.global.session.user.role == "admin" && this.global.session._core_.info.setup == "done1" && await this.global.presentQuestion("First-time setup", "Do you want to do the first-time setup of all modules?", "This takes around 5 minutes during which the system will be extremelly busy. After that, you will be able to use all the modules instantaneously.\nAlternatively, you can disregard this setup. You can either launch it later, meanwhile each module will be automatically set up during first use.", "firsttimesetup"))
		this.global.setup2Start(true);
}

}
