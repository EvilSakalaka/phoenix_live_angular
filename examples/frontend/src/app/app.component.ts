import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { Router } from '@angular/router';
import { AuthService } from './auth.service';

@Component({
  selector: 'app-root',
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  template: `
    <header class="topbar"><a class="brand" routerLink="/">LiveAngular</a><nav aria-label="Main navigation">
      @if (auth.user(); as user) { <a routerLink="/counter" routerLinkActive="active">Counter</a><a routerLink="/about" routerLinkActive="active">About</a><span class="identity">{{ user.email }}</span><button class="link-button" type="button" (click)="logout()">Sign out</button> }
      @else { <a routerLink="/login" routerLinkActive="active">Sign in</a><a class="nav-cta" routerLink="/register">Register</a> }
    </nav></header><main><router-outlet /></main>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class AppComponent {
  readonly auth = inject(AuthService);
  private readonly router = inject(Router);

  async logout(): Promise<void> {
    try {
      await this.auth.logout();
    } catch {
      // Local authentication is cleared in AuthService even if the request fails.
    } finally {
      await this.router.navigateByUrl('/login');
    }
  }
}
