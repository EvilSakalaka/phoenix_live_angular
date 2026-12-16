import {
  LIVE_ANGULAR_CONFIG,
  LiveAngularChannel,
  LiveAngularConnectionManager,
  LiveAngularConfig,
  liveAngularTopic,
} from './live-angular-transport';
import { TestBed } from '@angular/core/testing';

describe('LiveAngularConnectionManager', () => {
  it('creates one socket and unique protocol topics for view channels', () => {
    const channels: LiveAngularChannel[] = [];
    let socketCount = 0;
    const config: LiveAngularConfig = {
      endpoint: '/socket',
      socketFactory: () => {
        socketCount += 1;
        return {
          connect: () => undefined,
          disconnect: () => undefined,
          channel: (topic, params) => {
            const channel = { topic, params } as unknown as LiveAngularChannel;
            channels.push(channel);
            return channel;
          },
        };
      },
    };

    TestBed.configureTestingModule({
      providers: [
        { provide: LIVE_ANGULAR_CONFIG, useValue: config },
        { provide: LiveAngularConnectionManager, useFactory: () => new LiveAngularConnectionManager(config) },
      ],
    });
    const manager = TestBed.inject(LiveAngularConnectionManager);
    const first = manager.createViewChannel('counter', { user: 'one' });
    const second = manager.createViewChannel('counter', { user: 'two' });

    expect(socketCount).toBe(1);
    expect(first.topic).toMatch(/^la:counter:/);
    expect(second.topic).toMatch(/^la:counter:/);
    expect(first.topic).not.toBe(second.topic);
    expect(channels).toHaveLength(2);
  });

  it('validates topic parts', () => {
    expect(() => liveAngularTopic('counter:unsafe', 'instance')).toThrow();
    expect(liveAngularTopic('counter', 'instance')).toBe('la:counter:instance');
  });

  it('resolves parameter factories inside the Angular injection context', () => {
    let factoryCalls = 0;
    let socketParams: LiveAngularConfig['params'];
    const config: LiveAngularConfig = {
      endpoint: '/socket',
      params: () => {
        factoryCalls += 1;
        return { csrf: 'token' };
      },
      socketFactory: (_endpoint, options) => {
        socketParams = options.params;
        return {
          connect: () => undefined,
          disconnect: () => undefined,
          channel: (topic) => ({ topic } as LiveAngularChannel),
        };
      },
    };

    TestBed.configureTestingModule({
      providers: [
        { provide: LIVE_ANGULAR_CONFIG, useValue: config },
        { provide: LiveAngularConnectionManager, useFactory: () => new LiveAngularConnectionManager(config) },
      ],
    });

    TestBed.inject(LiveAngularConnectionManager);

    expect(factoryCalls).toBe(1);
    expect(socketParams).toEqual({ csrf: 'token' });
  });
});
