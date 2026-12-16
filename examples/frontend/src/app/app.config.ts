import { ApplicationConfig, inject, provideAppInitializer } from '@angular/core';
import { provideLiveAngular } from '@live-angular/core';
import { AuthService } from './auth.service';

export const appConfig: ApplicationConfig = {
  providers: [
    provideAppInitializer(() => inject(AuthService).initialize()),
    provideLiveAngular({
      endpoint: '/live-angular',
    }),
  ],
};
