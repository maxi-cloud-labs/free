import { NgModule } from '@angular/core';
import { Routes, RouterModule } from '@angular/router';
import { Controls } from './controls.page';

const routes: Routes = [{
	path: '',
	component: Controls
}];

@NgModule({
	imports: [RouterModule.forChild(routes)],
	exports: [RouterModule],
})

export class ControlsRoutingModule {}
