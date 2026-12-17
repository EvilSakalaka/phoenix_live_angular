import { ChangeDetectionStrategy, ChangeDetectorRef, Component, DestroyRef, Signal, inject } from '@angular/core';
import { LiveAngularConnectionManager, LiveAngularRef } from '@live-angular/core';

interface CounterState { readonly count: number; }

@Component({
  selector: 'app-counter-page',
  template: `
    <section class="counter page-width">
      <p class="eyebrow">Authenticated server view</p><h1>Live counter</h1>
      <p class="lede">One isolated Phoenix Channel process, rendered by Angular Signals.</p>
      <section class="card" aria-live="polite"><span class="label">Current count</span><strong class="count">{{ count() ?? '—' }}</strong><span class="status">{{ live.status() }}</span></section>
      <div class="actions"><button class="button" type="button" [disabled]="!live.connected()" (click)="increment()">Increment</button><button class="button secondary" type="button" [disabled]="!live.connected()" (click)="reset()">Reset</button></div>
      @if (live.error(); as error) { <p class="error" role="alert">{{ error.message }}</p> }
    </section>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CounterPageComponent {
  readonly live: LiveAngularRef<CounterState>;
  readonly count: Signal<number | undefined>;

  constructor() {
    const manager = inject(LiveAngularConnectionManager);
    const destroyRef = inject(DestroyRef);
    this.live = new LiveAngularRef<CounterState>(manager, 'counter', {}, inject(ChangeDetectorRef));
    this.count = this.live.select('count');
    destroyRef.onDestroy(() => this.live.destroy());
  }

  increment(): void { void this.live.pushEvent('increment').catch(() => undefined); }
  reset(): void { void this.live.pushEvent('reset').catch(() => undefined); }
}
