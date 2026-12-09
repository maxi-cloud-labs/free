import { Component, ViewChild, ElementRef, ChangeDetectorRef, ChangeDetectionStrategy, HostListener } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { IonModal } from '@ionic/angular';
import { JoyrideService } from 'ngx-joyride';
import { HttpClient } from '@angular/common/http';
import { Global } from '../env';
import { CategoriesBar } from '../myinterface';
import { BleService } from '../ble';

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
searchTerm: string = "";
cardIdCur = 0;
cardConfig;
cards = this.global.modulesData;
filteredCards;
filteredGithubStars;
sortProperty: string = "title";
sortDirection = { title:"asc", name:"asc", category:"asc" };
category: string = "All";
presentation: string = "cards";
showDetails: boolean = false;
showWeb: boolean = true;
showTerminal: boolean = false;
CategoriesBar = CategoriesBar;

constructor(public global: Global, private cdr: ChangeDetectorRef, private httpClient: HttpClient, private joyrideService: JoyrideService, private route: ActivatedRoute, public ble: BleService) {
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
		this.sortDirection = JSON.parse(data2);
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

private lastCtrlFPressTimestamp: number = 0;
@HostListener("document:keydown", ["$event"]) handleKeyboardEvent(event: KeyboardEvent) {
	const isCtrlF = (event.ctrlKey || event.metaKey) && event.key === "f";
	if (isCtrlF) {
		const currentTime = Date.now();
		const timeDifference = currentTime - this.lastCtrlFPressTimestamp;
		if (timeDifference < 5000) {
			this.lastCtrlFPressTimestamp = 0;
			this.global.dismissToast();
			return;
		} else {
			this.lastCtrlFPressTimestamp = currentTime;
			event.preventDefault();
			this.global.presentToast("Type Ctrl-F a second time for the browser search", "info", {} , true);
		}
	}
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

filterCards(typing = false) {
	const input = this.searchTerm.toLowerCase();
	if (!input.trim()) {
		this.filteredCards = this.cards.filter(card => {
			if (this.showTerminal == false && card.web == false)
				return false;
			if (this.category == "All")
				return true;
			else if (this.category == "Recommended")
				return card.recommended;
			else if (this.category == "Tag")
				return this.global.settings.tags.includes(card.module);
			else
				return card.category.includes(this.category);
		});
	} else {
		const isFinalized = input.endsWith(" ");
		const tokens = [...input.toLowerCase().matchAll(/"([^"]+)"|(\S+)/g)].map(m => m[1] || m[2]);
		let retAtLeastOnceTerminal = false;
		let retAtLeastOnceCategory = false;
		this.filteredCards = this.cards.filter(card => {
			const ret = this.validation(input, isFinalized, tokens, card.hayStack);
			if (ret) {
				if (this.showTerminal == false && card.web == false)
					retAtLeastOnceTerminal = true;
				if (this.category != "All")
					retAtLeastOnceCategory = true;
			}
			if (this.showTerminal == false && card.web == false)
				return false;
			if (this.category == "All")
				return ret;
			else if (this.category == "Recommended")
				return ret && card.recommended;
			else if (this.category == "Tag")
				return ret && this.global.settings.tags.includes(card.module);
			else
				return ret && card.category.includes(this.category);
		});
		if (typing && this.filteredCards.length == 0 && (retAtLeastOnceTerminal || retAtLeastOnceCategory)) {
			if (retAtLeastOnceTerminal)
				this.showTerminal = true;
			if (retAtLeastOnceCategory)
				this.category = "All";
			this.filterCards();
			return;
		}
	}
/*
	this.filteredCards = this.cards.filter(card => {
		if (this.showWeb == false && card.web == true)
			return false;
		if (this.showTerminal == false && card.web == false)
			return false;
		if (this.category == "All")
			return true;
		else if (this.category == "Recommended")
			return card.recommended;
		else if (this.category == "Tag")
			return this.global.settings.tags.includes(card.module);
		else
			return card.category.includes(this.category);
	});
*/
	this.filteredGithubStars = Object.values(this.filteredCards).reduce((sum, card) => { return sum + (card["githubStars"] ?? 0); }, 0);
	this.sortCards();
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

async info(module) {
	this.cardIdCur = this.global.modulesDataFindId(module);
	await this.modalModuleInfo.present();
}

closeModuleInfo() {
	this.modalModuleInfo.dismiss();
}

async settings(module) {
	this.cardIdCur = this.global.modulesDataFindId(module);
	if (this.cards[this.cardIdCur].config)
		await this.config();
	await this.modalModuleSettings.present();
}

async config() {
	const data = { module:this.global.modulesData[this.cardIdCur].module };
	this.cardConfig = await this.httpClient.post("/_app_/auth/module/config", JSON.stringify(data), { headers:{ "content-type": "application/json" } }).toPromise();
	this.global.consolelog(2, "Auth module-config: ", this.cardConfig);
}

closeModuleSettings() {
	this.modalModuleSettings.dismiss();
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
