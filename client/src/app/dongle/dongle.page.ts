import { Component } from '@angular/core';
import { Global } from '../env';

@Component({
	selector: 'app-dongle',
	templateUrl: 'dongle.page.html',
	standalone: false
})

export class Dongle {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }

constructor(public global: Global) {}

}
