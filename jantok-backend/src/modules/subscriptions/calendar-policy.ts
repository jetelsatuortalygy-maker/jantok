const DAY = 86_400_000;
export const dayKey = (date: Date) => date.toISOString().slice(0, 10);
export const dayDate = (value: string) => new Date(`${value}T00:00:00.000Z`);
export const addDays = (date: Date, count: number) =>
  new Date(date.getTime() + count * DAY);
export const businessDay = (now = new Date()) =>
  new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Almaty',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);

export const MEAL_SCHEDULE_KINDS = [
  'EVERY_DAY',
  'EVERY_OTHER_DAY',
  'WEEKDAYS',
] as const;

/** Days the customer picked when paying per day. `startDate` is a meal day. */
export type MealSchedule = {
  kind: (typeof MEAL_SCHEDULE_KINDS)[number];
  /** ISO weekdays, Monday is 1. Used by WEEKDAYS only. */
  weekdays: number[];
  weeks: number;
  startDate: string;
};

export function fitsSchedule(
  schedule: Pick<MealSchedule, 'kind' | 'weekdays' | 'startDate'>,
  day: Date,
) {
  if (schedule.kind === 'WEEKDAYS')
    return schedule.weekdays.includes(day.getUTCDay() || 7);
  if (schedule.kind === 'EVERY_OTHER_DAY')
    return (
      Math.round(
        (day.getTime() - dayDate(schedule.startDate).getTime()) / DAY,
      ) %
        2 ===
      0
    );
  return true;
}

/** Meal days in the chosen number of weeks, counted from `startDate`. */
export const scheduledDays = (schedule: MealSchedule) =>
  Array.from({ length: schedule.weeks * 7 }, (_, index) =>
    addDays(dayDate(schedule.startDate), index),
  ).filter((day) => fitsSchedule(schedule, day));

/** The schedule saved with the subscription; null for the 30-day one. */
export const savedSchedule = (pricingSnapshot: unknown) =>
  (pricingSnapshot as { schedule?: MealSchedule } | null)?.schedule ?? null;

export function nextUnoccupiedDay(
  after: Date,
  occupied: Iterable<string>,
  pauses: Array<{ startDate: Date; endDate: Date; cancelledAt?: Date | null }>,
  schedule: MealSchedule | null = null,
) {
  const dates = new Set(occupied);
  let candidate = addDays(after, 1);
  for (
    let attempt = 0;
    attempt < 3660;
    attempt++, candidate = addDays(candidate, 1)
  ) {
    if (dates.has(dayKey(candidate))) continue;
    if (schedule && !fitsSchedule(schedule, candidate)) continue;
    if (
      pauses.some(
        (p) =>
          !p.cancelledAt && p.startDate <= candidate && p.endDate >= candidate,
      )
    )
      continue;
    return candidate;
  }
  throw new Error('No available service date in the supported calendar');
}

export function subscriptionSummary(
  subscription: {
    serviceDays: Array<{ status: string; serviceDate: Date }>;
    pauses: Array<{
      startDate: Date;
      endDate: Date;
      cancelledAt?: Date | null;
    }>;
    currentEndDate: Date;
  },
  now = new Date(),
) {
  const today = dayDate(businessDay(now));
  const deliveredDays = subscription.serviceDays.filter(
    (d) => d.status === 'DELIVERED',
  ).length;
  const remaining = subscription.serviceDays.filter((d) =>
    ['PLANNED', 'DISPATCHED', 'FAILED_HELD'].includes(d.status),
  );
  const dates = remaining.map((d) => dayKey(d.serviceDate)).sort();
  return {
    paidDays: deliveredDays + remaining.length,
    deliveredDays,
    remainingDays: remaining.length,
    nextServiceDate: dates.find((d) => d >= dayKey(today)) ?? dates[0] ?? null,
    currentEndDate: subscription.currentEndDate,
    isPaused: subscription.pauses.some(
      (p) => !p.cancelledAt && p.startDate <= today && p.endDate >= today,
    ),
  };
}
