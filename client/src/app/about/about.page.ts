import { Component, ChangeDetectorRef } from '@angular/core';
import { Global } from '../env';

@Component({
	selector: 'app-about',
	templateUrl: 'about.page.html',
	standalone: false
})

export class About {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }
isDevCheckbox: boolean;

constructor(public global: Global, private cdr: ChangeDetectorRef) {}

async longCopyright() {
	this.global.developerSet();
	this.global.presentToast(this.global.developer ? "You are in developer mode now." : "You are in standard mode now.");
}

}
