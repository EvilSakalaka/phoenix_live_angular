import { TestBed } from '@angular/core/testing';
import {
  LIVE_ANGULAR_CONFIG,
  LiveAngularChannel,
  LiveAngularConnectionManager,
  LiveAngularConfig,
  LiveAngularParams,
  LiveAngularPush,
} from './live-angular-transport';
import {
  LiveAngularRef,
  LiveAngularUnknownOutcomeError,
} from './live-angular-ref';

class FakePush implements LiveAngularPush {
  private readonly callbacks = new Map<string, Array<(response?: unknown) => void>>();

  receive(status: 'ok' | 'error' | 'timeout', callback: (response?: unknown) => void): LiveAngularPush {
    const callbacks = this.callbacks.get(status) ?? [];
    callbacks.push(callback);
    this.callbacks.set(status, callbacks);
    return this;
  }

  trigger(status: 'ok' | 'error' | 'timeout', response?: unknown): void {
    for (const callback of this.callbacks.get(status) ?? []) callback(response);
  }
}

class FakeChannel implements LiveAngularChannel {
  readonly topic = 'la:counter:test-instance';
  readonly joinPush = new FakePush();
  readonly eventPush = new FakePush();
  readonly pushed: Array<{ event: string; payload: LiveAngularParams }> = [];
  private nextRef = 0;
  private readonly handlers = new Map<string, Map<number, (payload?: unknown) => void>>();
  private readonly errors = new Map<number, (reason?: unknown) => void>();
  private readonly closes = new Map<number, (payload?: unknown) => void>();

  join(): LiveAngularPush {
    return this.joinPush;
  }

  leave(): LiveAngularPush {
    return new FakePush();
  }

  on(event: string, callback: (response?: unknown) => void): number {
    const ref = ++this.nextRef;
    const handlers = this.handlers.get(event) ?? new Map<number, (payload?: unknown) => void>();
    handlers.set(ref, callback);
    this.handlers.set(event, handlers);
    return ref;
  }

  off(event: string, ref?: number): void {
    if (ref !== undefined) this.handlers.get(event)?.delete(ref);
  }

  onError(callback: (reason?: unknown) => void): number {
    const ref = ++this.nextRef;
    this.errors.set(ref, callback);
    return ref;
  }

  onClose(callback: (payload?: unknown) => void): number {
    const ref = ++this.nextRef;
    this.closes.set(ref, callback);
    return ref;
  }

  push(event: string, payload: LiveAngularParams): LiveAngularPush {
    this.pushed.push({ event, payload });
    return this.eventPush;
  }

  emit(event: string, payload: unknown): void {
    for (const callback of this.handlers.get(event)?.values() ?? []) callback(payload);
  }

  emitError(reason?: unknown): void {
    for (const callback of this.errors.values()) callback(reason);
  }
}

describe('LiveAngularRef', () => {
  let channel: FakeChannel;
  let ref: LiveAngularRef<{ count: number }>;

  beforeEach(() => {
    channel = new FakeChannel();
    const config: LiveAngularConfig = {
      endpoint: '/socket',
      socketFactory: () => ({
        connect: () => undefined,
        disconnect: () => undefined,
        channel: () => channel,
      }),
    };
    TestBed.configureTestingModule({
      providers: [
        { provide: LIVE_ANGULAR_CONFIG, useValue: config },
        { provide: LiveAngularConnectionManager, useFactory: () => new LiveAngularConnectionManager(config) },
      ],
    });
    ref = new LiveAngularRef(TestBed.inject(LiveAngularConnectionManager), 'counter');
  });

  it('applies the initial snapshot and ignores stale snapshots', () => {
    expect(ref.status()).toBe('connecting');
    channel.joinPush.trigger('ok', { protocol: 1, epoch: 'epoch-1', version: 0, state: { count: 1 } });
    expect(ref.status()).toBe('ready');
    expect(ref.state()).toEqual({ count: 1 });
    expect(ref.select('count')()).toBe(1);

    channel.emit('la:snapshot', { protocol: 1, epoch: 'epoch-1', version: 0, state: { count: 2 } });
    expect(ref.state()).toEqual({ count: 1 });
  });

  it('resolves events with the native Phoenix reply and updates the version', async () => {
    channel.joinPush.trigger('ok', { protocol: 1, epoch: 'epoch-1', version: 0, state: { count: 0 } });
    const result = ref.pushEvent('increment', {});
    expect(channel.pushed[0]).toEqual({ event: 'la:event', payload: expect.objectContaining({ name: 'increment' }) });
    const id = channel.pushed[0].payload['id'] as string;
    channel.eventPush.trigger('ok', { id, epoch: 'epoch-1', version: 1, result: { count: 1 } });
    await expect(result).resolves.toEqual({ count: 1 });
  });

  it('rejects events on disconnect without replaying them', async () => {
    channel.joinPush.trigger('ok', { protocol: 1, epoch: 'epoch-1', version: 0, state: { count: 0 } });
    const result = ref.pushEvent('increment', {});
    channel.emitError('offline');
    await expect(result).rejects.toBeInstanceOf(LiveAngularUnknownOutcomeError);
    expect(channel.pushed).toHaveLength(1);
    expect(ref.status()).toBe('disconnected');
    expect(ref.state()).toEqual({ count: 0 });
  });

  it('closes the channel and rejects future events when destroyed', async () => {
    channel.joinPush.trigger('ok', { protocol: 1, epoch: 'epoch-1', version: 0, state: { count: 0 } });
    ref.destroy();
    expect(ref.status()).toBe('closed');
    await expect(ref.pushEvent('increment', {})).rejects.toThrow('closed');
  });
});
