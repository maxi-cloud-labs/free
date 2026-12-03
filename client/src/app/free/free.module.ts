import { NgModule, NO_ERRORS_SCHEMA } from '@angular/core';
import { CommonModule } from '@angular/common';
import { IonicModule } from '@ionic/angular';
import { TranslateModule } from '@ngx-translate/core';
import { ComponentsModule } from '../components/components.module';
import { FreeRoutingModule } from './free-routing.module';
import { Free } from './free.page';

@NgModule({
	imports: [
		CommonModule,
		IonicModule,
		TranslateModule,
		ComponentsModule,
		FreeRoutingModule
	],
	schemas: [NO_ERRORS_SCHEMA],
	declarations: [Free]
})

export class FreeModule {}
