import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterLink } from '@angular/router';

@Component({
  selector: 'app-home-page',
  imports: [RouterLink],
  template: `
    <section class="hero page-width">
      <p class="eyebrow">Phoenix × Angular</p>
      <h1>Server state with a calm, typed client.</h1>
      <p class="lede">A LiveAngular playground with Phoenix Channels, Angular Signals and real session authentication.</p>
      <div class="actions"><a class="button" routerLink="/register">Create an account</a><a class="button secondary" routerLink="/login">Sign in</a></div>
    </section>
  `,
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomePageComponent {}
