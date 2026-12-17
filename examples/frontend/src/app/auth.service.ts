import { Injectable, signal } from '@angular/core';

export interface AuthUser {
  readonly id: number;
  readonly email: string;
}

interface AuthResponse {
  authenticated: boolean;
  user: AuthUser | null;
  error?: string;
  fields?: Record<string, string[]>;
}

@Injectable({ providedIn: 'root' })
export class AuthService {
  readonly user = signal<AuthUser | null>(null);
  readonly initialized = signal(false);
  readonly error = signal<string | null>(null);
  readonly csrfToken = signal<string | undefined>(undefined);

  async initialize(): Promise<void> {
    try {
      const csrf = await fetch('/api/auth/csrf', { credentials: 'same-origin' });
      if (!csrf.ok) throw new Error(`CSRF bootstrap failed (${csrf.status})`);
      const csrfBody = (await csrf.json()) as { csrf_token?: unknown };
      if (typeof csrfBody.csrf_token !== 'string' || csrfBody.csrf_token.length === 0) {
        throw new Error('CSRF token was not returned');
      }
      this.csrfToken.set(csrfBody.csrf_token);
      const response = await fetch('/api/auth/me', { credentials: 'same-origin' });
      const body = (await response.json()) as AuthResponse;
      this.user.set(body.user ?? null);
    } finally {
      this.initialized.set(true);
    }
  }

  async register(email: string, password: string): Promise<void> {
    await this.submit('/api/auth/register', { email, password });
  }

  async login(email: string, password: string): Promise<void> {
    await this.submit('/api/auth/login', { email, password });
  }

  async logout(): Promise<void> {
    try {
      await this.submit('/api/auth/logout', {}, false);
    } finally {
      this.user.set(null);
      this.csrfToken.set(undefined);

      try {
        await this.initialize();
      } catch {
        // The user is logged out locally even when CSRF reinitialization fails.
      }
    }
  }

  private async submit(
    path: string,
    payload: Record<string, string>,
    requireAuthenticated = true,
  ): Promise<void> {
    this.error.set(null);
    const response = await fetch(path, {
      method: 'POST', credentials: 'same-origin',
      headers: { 'content-type': 'application/json', 'x-csrf-token': this.csrfToken() ?? '' },
      body: JSON.stringify(payload),
    });
    const body = (await response.json()) as AuthResponse;
    if (!response.ok || (requireAuthenticated && !body.authenticated)) {
      const message = body.error === 'invalid_credentials' ? 'Invalid email or password.' : this.formatErrors(body);
      this.error.set(message);
      throw new Error(message);
    }
    this.user.set(body.user);
  }

  private formatErrors(body: AuthResponse): string {
    if (!body.fields) return 'The request could not be completed.';
    return Object.entries(body.fields).flatMap(([field, messages]) => messages.map((message) => `${field}: ${message}`)).join(' ');
  }
}
