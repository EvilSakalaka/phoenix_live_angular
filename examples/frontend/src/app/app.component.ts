import { ChangeDetectionStrategy, Component } from '@angular/core';
import { LiveAngularRef, injectLiveAngular } from '@live-angular/core';

interface CounterState {
  readonly count: number;
}

@Component({
  selector: 'app-root',
  template: `
    <main class="shell">
      <p class="eyebrow">Phoenix × Angular</p>
      <h1>Live counter</h1>
      <p class="lede">A server-authoritative state demo over Phoenix Channels.</p>

      <section class="card" aria-live="polite">
        <span class="label">Current count</span>
        <strong class="count">{{ count() ?? '—' }}</strong>
        <span class="status">{{ live.status() }}</span>
      </section>

      <div class="actions">
        <button type="button" [disabled]="!live.connected()" (click)="increment()">Increment</button>
        <button type="button" class="secondary" [disabled]="!live.connected()" (click)="reset()">Reset</button>
      </div>

      @if (live.error(); as error) {
        <p class="error" role="alert">{{ error.message }}</p>
      }
    </main>
  `,
  styles: ``,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class AppComponent {
  readonly live: LiveAngularRef<CounterState> = injectLiveAngular<CounterState>('counter');
  readonly count = this.live.select('count');

  increment(): void {
    void this.live.pushEvent('increment').catch(() => undefined);
  }

  reset(): void {
    void this.live.pushEvent('reset').catch(() => undefined);
  }
}
