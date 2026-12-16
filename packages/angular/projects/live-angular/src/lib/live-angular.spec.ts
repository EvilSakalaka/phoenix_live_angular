import { ComponentFixture, TestBed } from '@angular/core/testing';

import { LiveAngular } from './live-angular';

describe('LiveAngular', () => {
  let component: LiveAngular;
  let fixture: ComponentFixture<LiveAngular>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [LiveAngular],
    }).compileComponents();

    fixture = TestBed.createComponent(LiveAngular);
    component = fixture.componentInstance;
    await fixture.whenStable();
  });

  it('should create', () => {
    expect(component).toBeTruthy();
  });
});
