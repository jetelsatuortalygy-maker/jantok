import { DailyFulfillmentStatus } from '@prisma/client';

export type TransitionActor =
  'SYSTEM' | 'KITCHEN' | 'DELIVERY_PROVIDER' | 'STAFF';

export type TransitionRule = {
  from: DailyFulfillmentStatus;
  to: DailyFulfillmentStatus;
  actors: readonly TransitionActor[];
  retryable: boolean;
};

const s = DailyFulfillmentStatus;
export const DAILY_FULFILLMENT_TRANSITIONS: readonly TransitionRule[] = [
  { from: s.SCHEDULED, to: s.LOCKED, actors: ['SYSTEM'], retryable: true },
  {
    from: s.LOCKED,
    to: s.IN_PRODUCTION,
    actors: ['KITCHEN', 'STAFF'],
    retryable: true,
  },
  {
    from: s.IN_PRODUCTION,
    to: s.COOKED,
    actors: ['KITCHEN', 'STAFF'],
    retryable: true,
  },
  {
    from: s.COOKED,
    to: s.PACKING,
    actors: ['KITCHEN', 'STAFF'],
    retryable: true,
  },
  {
    from: s.PACKING,
    to: s.READY,
    actors: ['KITCHEN', 'STAFF'],
    retryable: true,
  },
  {
    from: s.READY,
    to: s.DELIVERY_CREATED,
    actors: ['SYSTEM'],
    retryable: true,
  },
  {
    from: s.DELIVERY_CREATED,
    to: s.COURIER_ASSIGNED,
    actors: ['DELIVERY_PROVIDER'],
    retryable: true,
  },
  {
    from: s.COURIER_ASSIGNED,
    to: s.COURIER_PICKED_UP,
    actors: ['DELIVERY_PROVIDER'],
    retryable: true,
  },
  {
    from: s.COURIER_PICKED_UP,
    to: s.ON_THE_WAY,
    actors: ['DELIVERY_PROVIDER'],
    retryable: true,
  },
  {
    from: s.ON_THE_WAY,
    to: s.ARRIVED,
    actors: ['DELIVERY_PROVIDER'],
    retryable: true,
  },
  {
    from: s.ARRIVED,
    to: s.DELIVERED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  // Staff close deliveries whose courier was called outside the API.
  ...[
    s.DELIVERY_CREATED,
    s.COURIER_ASSIGNED,
    s.COURIER_PICKED_UP,
    s.ON_THE_WAY,
  ].map((from) => ({
    from,
    to: s.DELIVERED,
    actors: ['STAFF'] as const,
    retryable: true,
  })),
  // No courier came: the packed order waits for another one.
  ...[s.DELIVERY_CREATED, s.COURIER_ASSIGNED].map((from) => ({
    from,
    to: s.READY,
    actors: ['SYSTEM'] as const,
    retryable: true,
  })),
  {
    from: s.COURIER_ASSIGNED,
    to: s.NO_ANSWER,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.ON_THE_WAY,
    to: s.NO_ANSWER,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.ARRIVED,
    to: s.NO_ANSWER,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.READY,
    to: s.DELIVERY_FAILED,
    actors: ['SYSTEM', 'STAFF'],
    retryable: true,
  },
  {
    from: s.DELIVERY_CREATED,
    to: s.DELIVERY_FAILED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.COURIER_ASSIGNED,
    to: s.DELIVERY_FAILED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.COURIER_PICKED_UP,
    to: s.DELIVERY_FAILED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.ON_THE_WAY,
    to: s.DELIVERY_FAILED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.ARRIVED,
    to: s.DELIVERY_FAILED,
    actors: ['DELIVERY_PROVIDER', 'STAFF'],
    retryable: true,
  },
  {
    from: s.SCHEDULED,
    to: s.SKIPPED,
    actors: ['SYSTEM', 'STAFF'],
    retryable: true,
  },
  {
    from: s.SCHEDULED,
    to: s.CANCELLED,
    actors: ['SYSTEM', 'STAFF'],
    retryable: true,
  },
  { from: s.LOCKED, to: s.CANCELLED, actors: ['STAFF'], retryable: true },
] as const;

const finalStatuses = new Set<DailyFulfillmentStatus>([
  s.DELIVERED,
  s.SKIPPED,
  s.CANCELLED,
  s.DELIVERY_FAILED,
  s.NO_ANSWER,
]);

export function isFinalFulfillmentStatus(status: DailyFulfillmentStatus) {
  return finalStatuses.has(status);
}

export function transitionRule(
  from: DailyFulfillmentStatus,
  to: DailyFulfillmentStatus,
  actor: TransitionActor,
) {
  return DAILY_FULFILLMENT_TRANSITIONS.find(
    (rule) =>
      rule.from === from && rule.to === to && rule.actors.includes(actor),
  );
}

export function mapProviderStatus(status: string) {
  const normalized = status.toLowerCase();
  const mapping: Record<string, DailyFulfillmentStatus | undefined> = {
    new: s.DELIVERY_CREATED,
    estimating: s.DELIVERY_CREATED,
    ready_for_approval: s.DELIVERY_CREATED,
    accepted: s.DELIVERY_CREATED,
    performer_lookup: s.DELIVERY_CREATED,
    performer_draft: s.DELIVERY_CREATED,
    performer_found: s.COURIER_ASSIGNED,
    pickup_arrived: s.COURIER_ASSIGNED,
    ready_for_pickup_confirmation: s.COURIER_ASSIGNED,
    pickuped: s.COURIER_PICKED_UP,
    delivery_arrived: s.ARRIVED,
    ready_for_delivery_confirmation: s.ARRIVED,
    delivered: s.DELIVERED,
    delivered_finish: s.DELIVERED,
    failed: s.DELIVERY_FAILED,
    estimating_failed: s.DELIVERY_FAILED,
    performer_not_found: s.DELIVERY_FAILED,
    cancelled: s.DELIVERY_FAILED,
    cancelled_with_payment: s.DELIVERY_FAILED,
    cancelled_by_taxi: s.DELIVERY_FAILED,
    cancelled_with_items_on_hands: s.DELIVERY_FAILED,
    returning: s.DELIVERY_FAILED,
    return_arrived: s.DELIVERY_FAILED,
    ready_for_return_confirmation: s.DELIVERY_FAILED,
    returned: s.DELIVERY_FAILED,
    returned_finish: s.DELIVERY_FAILED,
  };
  return mapping[normalized];
}
