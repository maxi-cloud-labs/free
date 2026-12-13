import { Component } from '@angular/core';
import { Global } from '../../env';

// Pi5 download popup: <app-download #download></app-download> then (click)="download.open()"
@Component({
	selector: 'app-download',
	templateUrl: './download.component.html',
	standalone: false
})

export class DownloadComponent {
L(st) { return this.global.mytranslate(st); }
isOpen: boolean = false;

constructor(public global: Global) {
}

open() {
	this.isOpen = true;
}

}
