import { Routes } from '@angular/router';
import { authGuard } from './auth.guard';
import { AboutPageComponent } from './pages/about-page.component';
import { CounterPageComponent } from './pages/counter-page.component';
import { HomePageComponent } from './pages/home-page.component';
import { LoginPageComponent } from './pages/login-page.component';
import { RegisterPageComponent } from './pages/register-page.component';

export const routes: Routes = [
  { path: '', component: HomePageComponent },
  { path: 'login', component: LoginPageComponent },
  { path: 'register', component: RegisterPageComponent },
  { path: 'counter', component: CounterPageComponent, canActivate: [authGuard] },
  { path: 'about', component: AboutPageComponent, canActivate: [authGuard] },
  { path: '**', redirectTo: '' },
];
