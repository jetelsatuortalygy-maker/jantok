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

export function nextUnoccupiedDay(
  after: Date,
  occupied: Iterable<string>,
  pauses: Array<{ startDate: Date; endDate: Date; cancelledAt?: Date | null }>,
) {
  const dates = new Set(occupied);
  let candidate = addDays(after, 1);
  for (
    let attempt = 0;
    attempt < 3660;
    attempt++, candidate = addDays(candidate, 1)
  ) {
    if (dates.has(dayKey(candidate))) continue;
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
