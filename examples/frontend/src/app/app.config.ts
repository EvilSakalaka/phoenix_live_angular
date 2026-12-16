import { ApplicationConfig, provideAppInitializer } from '@angular/core';
import { provideLiveAngular } from '@live-angular/core';

async function establishDemoSession(): Promise<void> {
  const response = await fetch('/demo/session', { credentials: 'same-origin' });
  if (!response.ok) {
    throw new Error(`Demo session bootstrap failed (${response.status})`);
  }
}

export const appConfig: ApplicationConfig = {
  providers: [
    provideAppInitializer(establishDemoSession),
    provideLiveAngular({ endpoint: '/live-angular' }),
  ],
};
