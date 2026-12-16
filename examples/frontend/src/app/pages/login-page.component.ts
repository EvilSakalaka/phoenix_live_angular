import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../auth.service';

@Component({
  selector: 'app-login-page',
  imports: [FormsModule, RouterLink],
  template: `
    <section class="form-card page-width narrow">
      <p class="eyebrow">Welcome back</p><h1>Sign in</h1><p class="muted">Use your account to open the protected demo.</p>
      <form (ngSubmit)="submit()">
        <label>Email <input name="email" type="email" autocomplete="email" [(ngModel)]="email" required /></label>
        <label>Password <input name="password" type="password" autocomplete="current-password" [(ngModel)]="password" required /></label>
        @if (error(); as message) { <p class="error" role="alert">{{ message }}</p> }
        <button class="button" type="submit" [disabled]="busy">{{ busy ? 'Signing in…' : 'Sign in' }}</button>
      </form>
      <p class="muted">No account yet? <a routerLink="/register">Register</a></p>
    </section>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class LoginPageComponent {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  email = ''; password = ''; busy = false; readonly error = this.auth.error;

  async submit(): Promise<void> {
    this.busy = true;
    try { await this.auth.login(this.email, this.password); await this.router.navigateByUrl('/counter'); }
    catch { /* AuthService exposes a sanitized form error. */ }
    finally { this.busy = false; }
  }
}
