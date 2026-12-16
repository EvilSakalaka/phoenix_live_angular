import { ApplicationConfig, provideAppInitializer } from '@angular/core';
import { provideLiveAngular } from '@live-angular/core';

let demoCsrfToken: string | undefined;

async function establishDemoSession(): Promise<void> {
  const response = await fetch('/demo/session', { credentials: 'same-origin' });
  if (!response.ok) {
    throw new Error(`Demo session bootstrap failed (${response.status})`);
  }

  const body = (await response.json()) as { csrf_token?: unknown };
  if (typeof body.csrf_token !== 'string' || body.csrf_token.length === 0) {
    throw new Error('Demo session bootstrap did not return a CSRF token');
  }

  demoCsrfToken = body.csrf_token;
}

export const appConfig: ApplicationConfig = {
  providers: [
    provideAppInitializer(establishDemoSession),
    provideLiveAngular({
      endpoint: '/live-angular',
      params: () => ({ _csrf_token: demoCsrfToken }),
    }),
  ],
};
