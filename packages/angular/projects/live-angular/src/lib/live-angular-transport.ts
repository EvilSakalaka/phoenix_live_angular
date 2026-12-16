import { Inject, Injectable, InjectionToken, OnDestroy, Provider, inject, makeEnvironmentProviders } from '@angular/core';
import { Socket } from 'phoenix';

export type LiveAngularParams = Record<string, unknown>;

export interface LiveAngularConfig {
  readonly endpoint: string;
  readonly params?: LiveAngularParams | (() => LiveAngularParams);
  readonly socketFactory?: LiveAngularSocketFactory;
}

export interface LiveAngularPush {
  receive(status: 'ok' | 'error' | 'timeout', callback: (response?: unknown) => void): LiveAngularPush;
}

export interface LiveAngularChannel {
  readonly topic: string;
  join(timeout?: number): LiveAngularPush;
  leave(timeout?: number): LiveAngularPush;
  on(event: string, callback: (response?: unknown) => void): number;
  off(event: string, ref?: number): void;
  onClose?(callback: (payload?: unknown) => void): number;
  onError?(callback: (reason?: unknown) => void): number;
  push(event: string, payload: LiveAngularParams, timeout?: number): LiveAngularPush;
}

export interface LiveAngularSocket {
  connect(): void;
  disconnect(callback?: () => void, code?: number, reason?: string): void;
  channel(topic: string, params?: LiveAngularParams): LiveAngularChannel;
  onOpen?(callback: () => void): string;
  onClose?(callback: (event?: unknown) => void): string;
  onError?(callback: (error?: unknown) => void): string;
  off?(refs: string[]): void;
}

export type LiveAngularSocketFactory = (
  endpoint: string,
  options: { params?: LiveAngularParams | (() => LiveAngularParams) },
) => LiveAngularSocket;

export const LIVE_ANGULAR_CONFIG = new InjectionToken<LiveAngularConfig>('LIVE_ANGULAR_CONFIG');

let fallbackInstanceSequence = 0;

function defaultSocketFactory(endpoint: string, options: { params?: LiveAngularParams | (() => LiveAngularParams) }): LiveAngularSocket {
  return new Socket(endpoint, options);
}

function isValidTopicPart(value: string): boolean {
  return value.length > 0 && value.length <= 128 && /^[A-Za-z0-9._~-]+$/.test(value);
}

export function createLiveAngularInstanceId(): string {
  if (globalThis.crypto?.randomUUID) {
    return globalThis.crypto.randomUUID();
  }

  fallbackInstanceSequence += 1;
  return `instance-${Date.now().toString(36)}-${fallbackInstanceSequence.toString(36)}`;
}

export function liveAngularTopic(viewKey: string, instanceId: string): string {
  if (!isValidTopicPart(viewKey)) {
    throw new Error('Invalid LiveAngular view key');
  }
  if (!isValidTopicPart(instanceId)) {
    throw new Error('Invalid LiveAngular instance id');
  }

  return `la:${viewKey}:${instanceId}`;
}

export interface LiveAngularViewChannel {
  readonly instanceId: string;
  readonly topic: string;
  readonly channel: LiveAngularChannel;
}

@Injectable()
export class LiveAngularConnectionManager implements OnDestroy {
  private readonly socket: LiveAngularSocket;

  constructor(@Inject(LIVE_ANGULAR_CONFIG) config: LiveAngularConfig) {
    const factory = config.socketFactory ?? defaultSocketFactory;
    // Resolve Angular-backed parameter factories while this service is being
    // constructed inside an injection context. Phoenix may evaluate socket
    // params later, outside Angular's injection context.
    const params = typeof config.params === 'function' ? config.params() : config.params;
    this.socket = factory(config.endpoint, { params });
  }

  ngOnDestroy(): void { this.close(); }

  connect(): void {
    this.socket.connect();
  }

  createViewChannel(viewKey: string, params: LiveAngularParams = {}): LiveAngularViewChannel {
    const instanceId = createLiveAngularInstanceId();
    const topic = liveAngularTopic(viewKey, instanceId);
    const channel = this.socket.channel(topic, { protocol: 1, params });
    return { instanceId, topic, channel };
  }

  close(): void {
    this.socket.disconnect();
  }
}

export function provideLiveAngular(config: LiveAngularConfig): ReturnType<typeof makeEnvironmentProviders> {
  const providers: Provider[] = [
    { provide: LIVE_ANGULAR_CONFIG, useValue: config },
    {
      provide: LiveAngularConnectionManager,
      useFactory: () => new LiveAngularConnectionManager(inject(LIVE_ANGULAR_CONFIG)),
    },
  ];
  return makeEnvironmentProviders(providers);
}
