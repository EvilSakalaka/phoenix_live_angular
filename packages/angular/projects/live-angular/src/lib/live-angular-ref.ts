import {
  ChangeDetectorRef,
  DestroyRef,
  Signal,
  computed,
  inject,
  signal,
} from '@angular/core';
import {
  LiveAngularChannel,
  LiveAngularConnectionManager,
  LiveAngularParams,
} from './live-angular-transport';

export type LiveAngularStatus = 'connecting' | 'ready' | 'disconnected' | 'error' | 'closed';

export interface LiveAngularErrorShape {
  readonly code?: string;
  readonly message?: string;
}

export class LiveAngularUnknownOutcomeError extends Error {
  constructor() {
    super('The event outcome is unknown because the connection was interrupted');
    this.name = 'LiveAngularUnknownOutcomeError';
  }
}

export class LiveAngularClosedError extends Error {
  constructor() {
    super('The LiveAngular reference is closed');
    this.name = 'LiveAngularClosedError';
  }
}

interface Snapshot {
  readonly protocol: 1;
  readonly epoch: string;
  readonly version: number;
  readonly state: Record<string, unknown>;
}

interface EventReply {
  readonly id: string;
  readonly epoch: string;
  readonly version: number;
  readonly result: unknown;
}

interface ErrorReply {
  readonly code: string;
  readonly message?: string;
}

interface PendingEvent {
  readonly resolve: (value: unknown) => void;
  readonly reject: (reason: unknown) => void;
  readonly timer: ReturnType<typeof setTimeout>;
}

export type LiveAngularEventHandler = (payload: unknown) => void;

let eventSequence = 0;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isSnapshot(value: unknown): value is Snapshot {
  if (!isRecord(value)) return false;
  const protocol = value['protocol'];
  const epoch = value['epoch'];
  const version = value['version'];
  const state = value['state'];
  return protocol === 1
    && typeof epoch === 'string'
    && typeof version === 'number'
    && Number.isInteger(version)
    && version >= 0
    && isRecord(state);
}

function isEventReply(value: unknown): value is EventReply {
  if (!isRecord(value)) return false;
  const version = value['version'];
  return typeof value['id'] === 'string'
    && typeof value['epoch'] === 'string'
    && typeof version === 'number'
    && Number.isInteger(version)
    && 'result' in value;
}

function isErrorReply(value: unknown): value is ErrorReply {
  return isRecord(value) && typeof value['code'] === 'string';
}

function errorFromReply(reply: ErrorReply): Error {
  const error = new Error(reply.message ?? reply.code);
  error.name = `LiveAngularError:${reply.code}`;
  return error;
}

export class LiveAngularRef<T extends object> {
  private readonly stateSignal = signal<T | undefined>(undefined);
  private readonly statusSignal = signal<LiveAngularStatus>('connecting');
  private readonly errorSignal = signal<Error | undefined>(undefined);
  private readonly pending = new Map<string, PendingEvent>();
  private readonly handlers = new Map<string, Set<LiveAngularEventHandler>>();
  private readonly channel: LiveAngularChannel;
  private readonly listenerRefs: Array<{ event: string; ref: number }> = [];
  private epoch: string | undefined;
  private version = -1;
  private destroyed = false;

  readonly state: Signal<T | undefined> = this.stateSignal.asReadonly();
  readonly status: Signal<LiveAngularStatus> = this.statusSignal.asReadonly();
  readonly connected = computed(() => this.statusSignal() === 'ready');
  readonly loading = computed(() => this.statusSignal() === 'connecting');
  readonly error: Signal<Error | undefined> = this.errorSignal.asReadonly();

  constructor(
    private readonly manager: LiveAngularConnectionManager,
    view: string,
    params: LiveAngularParams = {},
    private readonly changeDetector?: ChangeDetectorRef,
  ) {
    const viewChannel = manager.createViewChannel(view, params);
    this.channel = viewChannel.channel;
    this.installListeners();
    manager.log('channel-join-requested', { topic: this.channel.topic });
    manager.connect();
    this.channel.join().receive('ok', (payload) => this.manager.run(() => this.handleJoin(payload)))
      .receive('error', (payload) => this.manager.run(() => this.handleJoinError(payload)))
      .receive('timeout', () => this.manager.run(() => this.handleDisconnect(new LiveAngularUnknownOutcomeError())));
  }

  select<K extends keyof T>(key: K): Signal<T[K] | undefined> {
    return computed(() => this.stateSignal()?.[key]);
  }

  onEvent(name: string, handler: LiveAngularEventHandler): () => void {
    const handlers = this.handlers.get(name) ?? new Set<LiveAngularEventHandler>();
    handlers.add(handler);
    this.handlers.set(name, handlers);
    return () => handlers.delete(handler);
  }

  pushEvent(name: string, payload: LiveAngularParams = {}): Promise<unknown> {
    if (this.destroyed || this.statusSignal() === 'closed') {
      return Promise.reject(new LiveAngularClosedError());
    }
    if (this.statusSignal() !== 'ready') {
      return Promise.reject(new Error('LiveAngular is not ready'));
    }

    const id = `event-${Date.now().toString(36)}-${(++eventSequence).toString(36)}`;
    return new Promise<unknown>((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new LiveAngularUnknownOutcomeError());
      }, 10_000);
      this.pending.set(id, { resolve, reject, timer });
      this.channel.push('la:event', { id, name, payload }, 10_000)
        .receive('ok', (reply) => this.handleEventReply(reply))
        .receive('error', (reply) => this.handleEventError(reply))
        .receive('timeout', () => this.rejectPending(id, new LiveAngularUnknownOutcomeError()));
    });
  }

  destroy(): void {
    if (this.destroyed) return;
    this.destroyed = true;
    this.rejectAll(new LiveAngularClosedError());
    for (const { event, ref } of this.listenerRefs) this.channel.off(event, ref);
    this.channel.leave();
    this.handlers.clear();
    this.statusSignal.set('closed');
  }

  private installListeners(): void {
    this.listenerRefs.push({ event: 'la:snapshot', ref: this.channel.on('la:snapshot', (payload) => this.manager.run(() => this.handleSnapshot(payload))) });
    this.listenerRefs.push({ event: 'la:effect', ref: this.channel.on('la:effect', (payload) => this.manager.run(() => this.handleEffect(payload))) });
    const errorRef = this.channel.onError?.((reason) => this.manager.run(() => this.handleDisconnect(reason)));
    if (errorRef !== undefined) this.listenerRefs.push({ event: 'phx_error', ref: errorRef });
    const closeRef = this.channel.onClose?.(() => this.manager.run(() => {
      if (this.destroyed) return;
      this.statusSignal.set('closed');
      this.changeDetector?.markForCheck();
    }));
    if (closeRef !== undefined) this.listenerRefs.push({ event: 'phx_close', ref: closeRef });
  }

  private handleJoin(payload: unknown): void {
    if (this.destroyed) return;
    if (!isSnapshot(payload)) {
      this.manager.log('channel-join-invalid-snapshot', { topic: this.channel.topic });
      this.handleError(new Error('Invalid LiveAngular join snapshot'));
      return;
    }
    this.applySnapshot(payload);
    this.statusSignal.set('ready');
    this.errorSignal.set(undefined);
    this.changeDetector?.markForCheck();
    this.manager.log('channel-join-ready', {
      topic: this.channel.topic,
      epoch: payload.epoch,
      version: payload.version,
      stateKeys: Object.keys(payload.state).sort(),
    });
  }

  private handleJoinError(payload: unknown): void {
    this.manager.log('channel-join-error', { topic: this.channel.topic, payload });
    this.handleError(isErrorReply(payload) ? errorFromReply(payload) : new Error('LiveAngular join failed'));
  }

  private handleSnapshot(payload: unknown): void {
    if (!isSnapshot(payload) || this.destroyed) return;
    if (this.epoch !== undefined && payload.epoch !== this.epoch) return;
    if (payload.version <= this.version) return;
    this.applySnapshot(payload);
  }

  private applySnapshot(snapshot: Snapshot): void {
    this.epoch = snapshot.epoch;
    this.version = snapshot.version;
    this.stateSignal.set(snapshot.state as T);
    this.changeDetector?.markForCheck();
  }

  private handleEffect(payload: unknown): void {
    if (!isRecord(payload) || typeof payload['name'] !== 'string' || this.destroyed) return;
    for (const handler of this.handlers.get(payload['name']) ?? []) handler(payload['payload']);
  }

  private handleEventReply(payload: unknown): void {
    if (!isEventReply(payload) || payload.epoch !== this.epoch) return;
    const pending = this.pending.get(payload.id);
    if (!pending || payload.version < this.version) return;
    this.pending.delete(payload.id);
    clearTimeout(pending.timer);
    this.version = payload.version;
    pending.resolve(payload.result);
  }

  private handleEventError(payload: unknown): void {
    if (!isErrorReply(payload)) return;
    this.rejectMatchingError(errorFromReply(payload));
  }

  private rejectMatchingError(error: Error): void {
    const first = this.pending.keys().next().value as string | undefined;
    if (first) this.rejectPending(first, error);
  }

  private rejectPending(id: string, error: Error): void {
    const pending = this.pending.get(id);
    if (!pending) return;
    this.pending.delete(id);
    clearTimeout(pending.timer);
    pending.reject(error);
  }

  private rejectAll(error: Error): void {
    for (const id of [...this.pending.keys()]) this.rejectPending(id, error);
  }

  private handleDisconnect(reason: unknown): void {
    if (this.destroyed) return;
    this.manager.log('channel-disconnected', { topic: this.channel.topic, reason });
    this.statusSignal.set('disconnected');
    this.changeDetector?.markForCheck();
    this.rejectAll(new LiveAngularUnknownOutcomeError());
    if (reason instanceof Error) this.errorSignal.set(reason);
  }

  private handleError(error: Error): void {
    if (this.destroyed) return;
    this.manager.log('channel-error', { topic: this.channel.topic, message: error.message, name: error.name });
    this.errorSignal.set(error);
    this.statusSignal.set('error');
    this.changeDetector?.markForCheck();
    this.rejectAll(error);
  }
}

export function injectLiveAngular<T extends object>(view: string, params: LiveAngularParams = {}): LiveAngularRef<T> {
  const manager = inject(LiveAngularConnectionManager);
  const destroyRef = inject(DestroyRef);
  const ref = new LiveAngularRef<T>(manager, view, params);
  destroyRef.onDestroy(() => ref.destroy());
  return ref;
}
