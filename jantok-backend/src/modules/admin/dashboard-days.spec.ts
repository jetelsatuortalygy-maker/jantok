import { describe, expect, it } from 'vitest';
import { dashboardDays, isoDay } from './dashboard-days.js';

describe('dashboardDays', () => {
  it('uses the local date right after local midnight', () => {
    // 00:30 on 22 December in Astana is still 21 December in UTC.
    const days = dashboardDays(new Date('2026-12-21T19:30:00.000Z'));
    expect(isoDay(days.today)).toBe('2026-12-22');
    expect(isoDay(days.tomorrow)).toBe('2026-12-23');
    expect(days.dayStart.toISOString()).toBe('2026-12-21T19:00:00.000Z');
  });

  it('keeps the previous local date just before local midnight', () => {
    const days = dashboardDays(new Date('2026-12-21T18:59:00.000Z'));
    expect(isoDay(days.today)).toBe('2026-12-21');
  });

  it('covers 30 days ending today and 7 days starting tomorrow', () => {
    const days = dashboardDays(new Date('2026-12-21T10:00:00.000Z'));
    expect(days.month).toHaveLength(30);
    expect(days.month.at(-1)).toBe('2026-12-21');
    expect(isoDay(new Date(days.monthStart.getTime() + 5 * 3600000))).toBe(
      days.month[0],
    );
    expect(days.week[0]).toBe('2026-12-22');
    expect(days.week.at(-1)).toBe(isoDay(days.weekAhead));
  });
});
