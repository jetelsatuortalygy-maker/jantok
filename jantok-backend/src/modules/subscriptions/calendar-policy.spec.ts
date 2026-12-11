import { describe, expect, it } from 'vitest';
import {
  dayDate,
  dayKey,
  nextUnoccupiedDay,
  subscriptionSummary,
} from './calendar-policy.js';

describe('paid-day calendar', () => {
  it('extends beyond a pause which continues after the old end date', () => {
    const next = nextUnoccupiedDay(
      dayDate('2026-12-05'),
      ['2026-12-12'],
      [{ startDate: dayDate('2026-12-03'), endDate: dayDate('2026-12-11') }],
    );
    expect(dayKey(next)).toBe('2026-12-13');
  });

  it('does not consume transferred or disputed days as delivered', () => {
    const summary = subscriptionSummary(
      {
        serviceDays: [
          { status: 'DELIVERED', serviceDate: dayDate('2026-11-05') },
          { status: 'SKIPPED', serviceDate: dayDate('2026-11-06') },
          { status: 'PAUSED', serviceDate: dayDate('2026-11-07') },
          { status: 'CANCELLED', serviceDate: dayDate('2026-12-08') },
          { status: 'FAILED_HELD', serviceDate: dayDate('2026-11-08') },
          ...Array.from({ length: 28 }, (_, i) => ({
            status: 'PLANNED',
            serviceDate: new Date(Date.UTC(2026, 10, 9 + i)),
          })),
        ],
        pauses: [],
        currentEndDate: dayDate('2026-12-06'),
      },
      new Date('2026-11-09T00:00:00Z'),
    );
    expect(summary).toMatchObject({
      paidDays: 30,
      deliveredDays: 1,
      remainingDays: 29,
      isPaused: false,
    });
  });

  it('a future pause is inactive until the business date reaches it', () => {
    const data = {
      serviceDays: [],
      currentEndDate: dayDate('2026-12-06'),
      pauses: [
        { startDate: dayDate('2026-11-08'), endDate: dayDate('2026-11-10') },
      ],
    };
    expect(
      subscriptionSummary(data, new Date('2026-11-06T12:00:00Z')).isPaused,
    ).toBe(false);
    expect(
      subscriptionSummary(data, new Date('2026-11-07T19:00:00Z')).isPaused,
    ).toBe(true);
    expect(
      subscriptionSummary(data, new Date('2026-11-10T19:00:00Z')).isPaused,
    ).toBe(false);
  });

  it('a cancelled pause no longer blocks dates', () => {
    expect(
      dayKey(
        nextUnoccupiedDay(
          dayDate('2026-11-06'),
          [],
          [
            {
              startDate: dayDate('2026-11-07'),
              endDate: dayDate('2026-11-10'),
              cancelledAt: new Date(),
            },
          ],
        ),
      ),
    ).toBe('2026-11-07');
  });
});
