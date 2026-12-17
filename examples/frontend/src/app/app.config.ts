import { ApplicationConfig, inject, provideAppInitializer } from '@angular/core';
import { provideLiveAngular } from '@live-angular/core';
import { AuthService } from './auth.service';

export const appConfig: ApplicationConfig = {
  providers: [
    provideAppInitializer(() => inject(AuthService).initialize()),
    provideLiveAngular({
      endpoint: '/live-angular',
      logger: (message, details) => console.debug(`[LiveAngular] ${message}`, details ?? ''),
      params: () => ({
        _csrf_token: inject(AuthService).csrfToken() ?? '',
      }),
    }),
  ],
};
