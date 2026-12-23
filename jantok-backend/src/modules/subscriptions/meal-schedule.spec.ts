import 'reflect-metadata';
import { plainToInstance } from 'class-transformer';
import { validateSync } from 'class-validator';
import { describe, expect, it } from 'vitest';
import {
  dayDate,
  dayKey,
  nextUnoccupiedDay,
  scheduledDays,
  type MealSchedule,
} from './calendar-policy.js';
import { CreateQuoteDto } from './subscription.dto.js';

const schedule = (value: Partial<MealSchedule>): MealSchedule => ({
  kind: 'EVERY_DAY',
  weekdays: [],
  weeks: 1,
  startDate: '2026-12-25', // Friday
  ...value,
});
const days = (value: Partial<MealSchedule>) =>
  scheduledDays(schedule(value)).map(dayKey);

describe('meal days picked by the customer', () => {
  it('counts whole weeks from the first possible day', () => {
    expect(days({})).toHaveLength(7);
    expect(days({ kind: 'EVERY_OTHER_DAY' })).toEqual([
      '2026-12-25',
      '2026-12-27',
      '2026-12-29',
      '2026-12-31',
    ]);
    expect(days({ kind: 'WEEKDAYS', weekdays: [2], weeks: 4 })).toEqual([
      '2026-12-29',
      '2027-01-05',
      '2027-01-12',
      '2027-01-19',
    ]);
    expect(days({ kind: 'WEEKDAYS', weekdays: [7] })).toEqual(['2026-12-27']);
  });

  it('moves a skipped day to the next day of the same rhythm', () => {
    const next = (after: string, value: Partial<MealSchedule>) =>
      dayKey(nextUnoccupiedDay(dayDate(after), [], [], schedule(value)));
    expect(next('2027-01-19', { kind: 'WEEKDAYS', weekdays: [2] })).toBe(
      '2027-01-26',
    );
    expect(next('2026-12-31', { kind: 'EVERY_OTHER_DAY' })).toBe('2027-01-02');
  });

  it('rejects an empty or wrong choice of days', () => {
    const errors = (value: object) =>
      validateSync(
        plainToInstance(CreateQuoteDto, {
          addressId: '4d3f6a52-7a53-4a35-9c0e-5d3d5c7b1a11',
          memberIds: ['4d3f6a52-7a53-4a35-9c0e-5d3d5c7b1a12'],
          startDate: '2026-12-25',
          schedule: value,
        }),
      ).length;
    expect(errors({ kind: 'WEEKDAYS', weekdays: [2, 4], weeks: 2 })).toBe(0);
    expect(errors({ kind: 'EVERY_OTHER_DAY', weeks: 1 })).toBe(0);
    expect(errors({ kind: 'WEEKDAYS', weekdays: [], weeks: 2 })).toBe(1);
    expect(errors({ kind: 'WEEKDAYS', weekdays: [8], weeks: 2 })).toBe(1);
    expect(errors({ kind: 'EVERY_DAY', weeks: 5 })).toBe(1);
  });
});
