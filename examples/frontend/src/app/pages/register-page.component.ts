import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { AuthService } from '../auth.service';

@Component({
  selector: 'app-register-page',
  imports: [FormsModule, RouterLink],
  template: `
    <section class="form-card page-width narrow">
      <p class="eyebrow">Get started</p><h1>Create account</h1><p class="muted">Use at least eight characters for your password.</p>
      <form (ngSubmit)="submit()">
        <label>Email <input name="email" type="email" autocomplete="email" [(ngModel)]="email" required /></label>
        <label>Password <input name="password" type="password" autocomplete="new-password" [(ngModel)]="password" minlength="8" required /></label>
        @if (error(); as message) { <p class="error" role="alert">{{ message }}</p> }
        <button class="button" type="submit" [disabled]="busy">{{ busy ? 'Creating…' : 'Create account' }}</button>
      </form>
      <p class="muted">Already registered? <a routerLink="/login">Sign in</a></p>
    </section>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class RegisterPageComponent {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  email = ''; password = ''; busy = false; readonly error = this.auth.error;

  async submit(): Promise<void> {
    this.busy = true;
    try { await this.auth.register(this.email, this.password); await this.router.navigateByUrl('/counter'); }
    catch { /* AuthService exposes a sanitized form error. */ }
    finally { this.busy = false; }
  }
}
