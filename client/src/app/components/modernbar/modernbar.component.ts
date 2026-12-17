import { Component, ViewChild, ElementRef, ChangeDetectorRef, HostListener, Input } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router } from '@angular/router';
import { Categories, CategoriesOrg } from '../../myinterface';
import { Global } from '../../env';

@Component({
	selector: 'app-modernbar',
	templateUrl: './modernbar.component.html',
	standalone: false
})

export class ModernbarComponent {
LG(st) { return this.global.mytranslateG(st); }
LMT(st) { return this.global.mytranslateMT(st); }
@Input() PreBuyExperience = false;
showSidebar: boolean = false;
@ViewChild("searchTermE") searchTermE: ElementRef;
private documentClickListener: (() => void) | null = null;
cards = this.global.modulesData;
category: string = "All";
showUserMenu = false;
showDemoMenu = false;
searchedCards = [];
searchedGithubStars;
CategoriesOrgO = Object.values(CategoriesOrg);
showMenuCategories = false;
searchTerm: string = "";
categoriesTitle = "";
categoriesAppCount = 0;
categoriesAppStars = 0;
showRss = false;
rssList = null;

constructor(public global: Global, private cdr: ChangeDetectorRef, private route: ActivatedRoute, private router: Router) {
	this.searchCards();
	this.showMenuCategories = false;
	this.router.events.pipe(takeUntilDestroyed()).subscribe(event => {
		if (event instanceof NavigationEnd) {
			this.searchTerm = "";
			this.showSidebar = false;
			this.showMenuCategories = false;
			this.showUserMenu = false;
			this.showDemoMenu = false;
			this.searchCards();
			this.cdr.markForCheck();
		}
	});
	this.route.queryParams.subscribe((params) => { this.paramInit(params); } );
}

ngOnDestroy() {
	if (this.documentClickListener) {
		this.documentClickListener();
		this.documentClickListener = null;
	}
}

paramInit(params) {
	let CategoriesVisibleAll = true;
	let CategoriesVisible = [];
	if (params["category"]) {
		if (CategoriesOrg[params["category"]]) {
			CategoriesVisible = CategoriesOrg[params["category"]].categories;
			CategoriesVisibleAll = false;
		}
		if (Categories[params["category"]]) {
			CategoriesVisible = [params["category"]];
			CategoriesVisibleAll = false;
		}
	}
	if (CategoriesVisibleAll) {
		this.categoriesTitle = "";
		this.categoriesAppCount = Object.values(this.cards).length;
		this.categoriesAppStars = Object.values(this.cards).reduce((sum, card) => { return sum + (card["githubStars"] ?? 0); }, 0);
	} else {
		this.categoriesTitle = params["category"];
		this.categoriesAppCount = Object.values(this.cards).filter(({ category }) => CategoriesVisible.includes(category)).length
		this.categoriesAppStars = Object.values(this.cards).filter(({ category }) => CategoriesVisible.includes(category)).reduce((sum, card) => { return sum + (card["githubStars"] ?? 0); }, 0);
	}
}

refresh() {
	this.cdr.detectChanges();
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

toggleUserMenu() {
	this.showUserMenu = !this.showUserMenu;
}

getInitials() {
	const st = this.global.session?.user?.name ?? "";
	const nameParts = st.trim().split(" ");
	const initials = nameParts.map(name => name.charAt(0)).join("").toUpperCase();
	return initials;
}

private lastCtrlFPressTimestamp: number = 0;
@HostListener("document:keydown", ["$event"]) handleKeyboardEvent(event: KeyboardEvent) {
	const isCtrlF = (event.ctrlKey || event.metaKey) && event.key === "f";
	if (isCtrlF && this.PreBuyExperience == false) {
		const currentTime = Date.now();
		const timeDifference = currentTime - this.lastCtrlFPressTimestamp;
		if (timeDifference < 5000) {
			this.lastCtrlFPressTimestamp = 0;
			this.global.dismissToast();
			this.searchTermE.nativeElement.blur();
			return;
		} else {
			this.lastCtrlFPressTimestamp = currentTime;
			event.preventDefault();
			this.searchTermE.nativeElement.focus();
			this.global.presentToast("Type Ctrl-F a second time for the browser search", "info", {} , true);
		}
	}
}

searchCards(typing = false) {
	const input = this.searchTerm.toLowerCase();
	if (!input.trim()) {
		this.searchedCards = this.cards.filter(card => {
			if (this.global.showTerminal == false && card.web == false)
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
		this.searchedCards = this.cards.filter(card => {
			const ret = this.validation(input, isFinalized, tokens, card.hayStack);
			if (ret) {
				if (this.global.showTerminal == false && card.web == false)
					retAtLeastOnceTerminal = true;
				if (this.category != "All")
					retAtLeastOnceCategory = true;
			}
			if (this.global.showTerminal == false && card.web == false)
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
		if (typing && this.searchedCards.length == 0 && (retAtLeastOnceTerminal || retAtLeastOnceCategory)) {
			if (retAtLeastOnceTerminal)
				this.global.showTerminal = true;
			if (retAtLeastOnceCategory)
				this.category = "All";
			this.searchCards();
			return;
		}
	}
	this.searchedGithubStars = Object.values(this.searchedCards).reduce((sum, card) => { return sum + (card["githubStars"] ?? 0); }, 0);
	if (this.searchTerm != "" && this.searchTermE)
		this.searchTermE.nativeElement.focus();
}

// RSS per module, fetched only when the list is opened
async rssToggle() {
	this.showRss = !this.showRss;
	if (!this.showRss)
		return;
	this.rssList = null;
	this.rssList = await this.global.statsRss();
	this.cdr.markForCheck();
}

rssName(m) {
	return this.cards.find(card => card.module == m)?.name ?? m;
}

searchEnter() {
	if (this.searchedCards.length == 1)
		this.router.navigate(["/app"], { queryParams: { name: this.searchedCards[0].module } });
}

tag(m) {
	this.cards[this.global.modulesDataFindId(m)]["tag"] = !this.cards[this.global.modulesDataFindId(m)]["tag"];
	this.global.settings.tags = this.cards.filter(card => card.tag === true).map(card => card.module);//.join("|");
	this.global.settingsSave();
	if (this.category == "Tag")
		this.searchCards();
	}

}
