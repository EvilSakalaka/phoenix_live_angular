import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import {
  LIVE_ANGULAR_CONFIG,
  LiveAngularChannel,
  LiveAngularConnectionManager,
  LiveAngularConfig,
  LiveAngularPush,
  provideLiveAngular,
} from '@live-angular/core';
import { AppComponent } from './app.component';

class FakePush implements LiveAngularPush {
  receive(_status: 'ok' | 'error' | 'timeout', _callback: (response?: unknown) => void): LiveAngularPush {
    return this;
  }
}

class FakeChannel implements LiveAngularChannel {
  readonly topic = 'la:counter:test';

  join(): LiveAngularPush {
    return new FakePush();
  }

  leave(): LiveAngularPush {
    return new FakePush();
  }

  on(_event: string, _callback: (response?: unknown) => void): number {
    return 1;
  }

  off(_event: string, _ref?: number): void {}

  onClose(_callback: (payload?: unknown) => void): number {
    return 1;
  }

  onError(_callback: (reason?: unknown) => void): number {
    return 1;
  }

  push(_event: string, _payload: Record<string, unknown>): LiveAngularPush {
    return new FakePush();
  }
}

describe('AppComponent', () => {
  it('creates the demo component', () => {
    const config: LiveAngularConfig = {
      endpoint: '/live-angular',
      socketFactory: () => ({
        connect: () => undefined,
        disconnect: () => undefined,
        channel: () => new FakeChannel(),
      }),
    };
    TestBed.configureTestingModule({
      imports: [AppComponent],
      providers: [
        provideRouter([]),
        { provide: LIVE_ANGULAR_CONFIG, useValue: config },
        { provide: LiveAngularConnectionManager, useFactory: () => new LiveAngularConnectionManager(config) },
      ],
    });
    const fixture = TestBed.createComponent(AppComponent);
    expect(fixture.componentInstance).toBeTruthy();
  });

  it('resolves the manager from the production provider configuration', () => {
    TestBed.configureTestingModule({
      providers: [
        provideLiveAngular({
          endpoint: '/live-angular',
          socketFactory: () => ({
            connect: () => undefined,
            disconnect: () => undefined,
            channel: () => new FakeChannel(),
          }),
        }),
      ],
    });

    expect(TestBed.inject(LiveAngularConnectionManager)).toBeInstanceOf(LiveAngularConnectionManager);
  });
});
