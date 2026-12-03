import { NgModule } from '@angular/core';
import { Routes, RouterModule } from '@angular/router';
import { Free } from './free.page';

const routes: Routes = [{
	path: '',
	component: Free
}];

@NgModule({
	imports: [RouterModule.forChild(routes)],
	exports: [RouterModule],
})

export class FreeRoutingModule {}
