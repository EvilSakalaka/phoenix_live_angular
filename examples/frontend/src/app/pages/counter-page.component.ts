import { ChangeDetectionStrategy, Component } from '@angular/core';
import { LiveAngularRef, injectLiveAngular } from '@live-angular/core';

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
  readonly live: LiveAngularRef<CounterState> = injectLiveAngular<CounterState>('counter');
  readonly count = this.live.select('count');
  increment(): void { void this.live.pushEvent('increment').catch(() => undefined); }
  reset(): void { void this.live.pushEvent('reset').catch(() => undefined); }
}
