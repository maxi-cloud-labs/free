import { Component } from '@angular/core';
import { Global } from '../../env';

// Pi5 download popup: <app-download #download></app-download> then (click)="download.open()"
@Component({
	selector: 'app-download',
	templateUrl: './download.component.html',
	standalone: false
})

export class DownloadComponent {
LG(st) { return this.global.mytranslateG(st); }
isOpen: boolean = false;
starred: boolean = false;

constructor(public global: Global) {
}

open() {
	this.isOpen = true;
}

}
