import { InjectionToken, NgZone, Optional, Provider, makeEnvironmentProviders } from '@angular/core';
import { Socket } from 'phoenix';

export type LiveAngularParams = Record<string, unknown>;

export type LiveAngularLogger = (message: string, details?: unknown) => void;

export interface LiveAngularConfig {
  readonly endpoint: string;
  readonly params?: LiveAngularParams | (() => LiveAngularParams);
  readonly socketFactory?: LiveAngularSocketFactory;
  readonly logger?: LiveAngularLogger;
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

export class LiveAngularConnectionManager {
  private readonly socket: LiveAngularSocket;
  private readonly logger?: LiveAngularLogger;
  private readonly zone?: NgZone;

  constructor(config: LiveAngularConfig, zone?: NgZone) {
    this.logger = config.logger;
    this.zone = zone;
    const factory = config.socketFactory ?? defaultSocketFactory;
    // Resolve Angular-backed parameter factories while this service is being
    // constructed inside an injection context. Phoenix may evaluate socket
    // params later, outside Angular's injection context.
    const params = typeof config.params === 'function' ? config.params() : config.params;
    this.logger?.('socket-created', {
      endpoint: config.endpoint,
      paramKeys: params ? Object.keys(params).sort() : [],
    });
    this.socket = factory(config.endpoint, { params });
    this.socket.onOpen?.(() => this.logger?.('socket-open'));
    this.socket.onClose?.((event) => this.logger?.('socket-close', event));
    this.socket.onError?.((error) => this.logger?.('socket-error', error));
  }

  connect(): void {
    this.logger?.('socket-connect-requested');
    this.socket.connect();
  }

  createViewChannel(viewKey: string, params: LiveAngularParams = {}): LiveAngularViewChannel {
    const instanceId = createLiveAngularInstanceId();
    const topic = liveAngularTopic(viewKey, instanceId);
    const channel = this.socket.channel(topic, { protocol: 1, params });
    this.logger?.('channel-created', { viewKey, topic });
    return { instanceId, topic, channel };
  }

  log(message: string, details?: unknown): void {
    this.logger?.(message, details);
  }

  run(callback: () => void): void {
    if (this.zone) {
      this.zone.run(callback);
    } else {
      callback();
    }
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
      useFactory: (resolvedConfig: LiveAngularConfig, zone: NgZone) =>
        new LiveAngularConnectionManager(resolvedConfig, zone),
      deps: [LIVE_ANGULAR_CONFIG, [new Optional(), NgZone]],
    },
  ];
  return makeEnvironmentProviders(providers);
}
