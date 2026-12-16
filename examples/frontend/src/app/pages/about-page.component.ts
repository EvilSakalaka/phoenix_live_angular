import { ChangeDetectionStrategy, Component } from '@angular/core';

@Component({
  selector: 'app-about-page',
  template: `
    <section class="content-card page-width narrow">
      <p class="eyebrow">Protected page</p><h1>About LiveAngular</h1>
      <p>LiveAngular keeps Angular in charge of rendering while Phoenix Channels owns authenticated server state and per-view process isolation.</p>
      <div class="facts"><span>Angular Signals</span><span>Phoenix Channels</span><span>JSON-safe state</span></div>
    </section>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class AboutPageComponent {}
