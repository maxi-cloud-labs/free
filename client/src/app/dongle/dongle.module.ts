import { NgModule, NO_ERRORS_SCHEMA } from '@angular/core';
import { CommonModule } from '@angular/common';
import { IonicModule } from '@ionic/angular';
import { TranslateModule } from '@ngx-translate/core';
import { ComponentsModule } from '../components/components.module';
import { DongleRoutingModule } from './dongle-routing.module';
import { Dongle } from './dongle.page';

@NgModule({
	imports: [
		CommonModule,
		IonicModule,
		TranslateModule,
		ComponentsModule,
		DongleRoutingModule
	],
	schemas: [NO_ERRORS_SCHEMA],
	declarations: [Dongle]
})

export class DongleModule {}
