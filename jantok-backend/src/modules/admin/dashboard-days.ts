const DAY_MS = 86400000;
/** Kazakhstan has used a single UTC+5 offset without DST since March 2024. */
const LOCAL_OFFSET_MS = 5 * 3600000;

export const isoDay = (date: Date) => date.toISOString().slice(0, 10);

/**
 * Calendar boundaries for the staff dashboard. `today`, `tomorrow` and
 * `weekAhead` are UTC midnights that match DATE columns; the `*Start` values are
 * instants of local midnight for timestamp columns.
 */
export function dashboardDays(now: Date) {
  const today = new Date(
    Math.floor((now.getTime() + LOCAL_OFFSET_MS) / DAY_MS) * DAY_MS,
  );
  const plus = (days: number) => new Date(today.getTime() + days * DAY_MS);
  const localMidnight = (days: number) =>
    new Date(plus(days).getTime() - LOCAL_OFFSET_MS);
  return {
    today,
    tomorrow: plus(1),
    weekAhead: plus(7),
    dayStart: localMidnight(0),
    weekStart: localMidnight(-6),
    monthStart: localMidnight(-29),
    previousMonthStart: localMidnight(-59),
    month: Array.from({ length: 30 }, (_, index) => isoDay(plus(index - 29))),
    week: Array.from({ length: 7 }, (_, index) => isoDay(plus(index + 1))),
  };
}
