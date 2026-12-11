import { afterEach, describe, expect, it, vi } from 'vitest';
import { SubscriptionService } from './subscription.service.js';

describe('add-on checkout against immutable accepted quote storage', () => {
  afterEach(() => vi.unstubAllEnvs());
  it('persists provider confirmation before the quote becomes immutable', async () => {
    vi.stubEnv('APP_ENV', 'test');
    const subscription = {
      id: 'subscription',
      householdId: 'household',
      participants: [{ id: 'participant', memberId: 'member' }],
      serviceDays: [{ id: 'day', serviceDate: new Date('2099-01-01') }],
    };
    let quote = {
      id: 'quote',
      type: 'STANDALONE_ADDON',
      memberId: 'member',
      subscription,
      status: 'ACTIVE',
      expiresAt: new Date('2099-01-01'),
      serviceDates: ['2099-01-01'],
      cashKzt: 450,
      bonusKzt: 100,
      breakdownSnapshot: {
        addonId: 'addon',
        quantity: 1,
        serviceDate: '2099-01-01',
        addonSnapshot: { id: 'addon' },
      },
    };
    const charge = {
      id: 'charge',
      cashKzt: 450,
      bonusKzt: 100,
      status: 'PENDING',
    };
    const tx = {
      $executeRaw: vi.fn(),
      subscriptionCharge: {
        findUnique: vi.fn().mockResolvedValue(null),
        create: vi.fn().mockResolvedValue(charge),
        update: vi.fn().mockResolvedValue({ ...charge, status: 'PAID' }),
      },
      subscriptionChangeQuote: {
        findUniqueOrThrow: vi.fn(async () => quote),
        // Mirrors the PostgreSQL accepted_subscription_change_quotes_immutable trigger.
        update: vi.fn(async ({ data }) => {
          if (quote.status === 'ACCEPTED')
            throw new Error('accepted quote is immutable');
          quote = { ...quote, ...data };
          return quote;
        }),
      },
      subscriptionServiceDay: {
        findUniqueOrThrow: vi
          .fn()
          .mockResolvedValue({ id: 'day', status: 'PLANNED' }),
      },
      addon: { updateMany: vi.fn().mockResolvedValue({ count: 1 }) },
      standaloneAddonOrder: {
        findUnique: vi.fn().mockResolvedValue(null),
        upsert: vi.fn().mockResolvedValue({ id: 'addon-order' }),
      },
    };
    const db = {
      ...tx,
      subscription: { findFirst: vi.fn().mockResolvedValue(subscription) },
      subscriptionChangeQuote: {
        ...tx.subscriptionChangeQuote,
        findFirst: vi.fn(async () => quote),
      },
      $transaction: vi.fn(async (work) => work(tx)),
    };
    const payment = {
      captureDemoChangePayment: vi.fn().mockResolvedValue({
        provider: 'LOCAL_SIMULATOR',
        operationId: 'captured-operation',
        status: 'CAPTURED',
        amountKzt: 450,
      }),
    };
    const loyalty = { settleChangeCharge: vi.fn().mockResolvedValue(45) };
    const nutrition = {
      assertAddonForMember: vi.fn().mockResolvedValue({ id: 'addon' }),
    };
    const service = new SubscriptionService(
      db as never,
      {} as never,
      payment as never,
      loyalty as never,
      nutrition as never,
    );
    const result = await service.changeCheckout('user', 'subscription', {
      quoteId: 'quote',
      idempotencyKey: 'pay-once',
    });
    expect(result.status).toBe('PAID');
    expect(quote.status).toBe('ACCEPTED');
    expect(quote.breakdownSnapshot).toMatchObject({
      payment: { operationId: 'captured-operation', amountKzt: 450 },
    });
    expect(payment.captureDemoChangePayment).toHaveBeenCalledTimes(1);
    expect(loyalty.settleChangeCharge).toHaveBeenCalledTimes(1);
  });
});
