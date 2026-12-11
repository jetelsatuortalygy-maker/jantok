import { describe, expect, it, vi } from 'vitest';
import { SubscriptionService } from './subscription.service.js';
import { PaymentService } from '../payments/payment.service.js';

describe('replayed financial and calendar requests', () => {
  it.each(['skip', 'pause'] as const)(
    'checks ownership before a replay of %s can return another household data',
    async (method) => {
      const replay = vi.fn().mockResolvedValue({ id: 'secret' });
      const db = {
        subscription: { findFirst: vi.fn().mockResolvedValue(null) },
        serviceDayEvent: { findUnique: replay },
        subscriptionPause: { findUnique: replay },
      };
      const service = new SubscriptionService(
        db as never,
        {} as never,
        {} as never,
        {} as never,
        {} as never,
      );
      const request = {
        idempotencyKey: 'known-foreign-key',
        serviceDate: '2026-11-10',
        startDate: '2026-11-10',
        endDate: '2026-11-11',
      };
      await expect(
        service[method]('attacker', 'foreign-subscription', request),
      ).rejects.toThrow('Subscription not found');
      expect(replay).not.toHaveBeenCalled();
    },
  );

  it('replays skip with the same replacement day rather than the skipped original', async () => {
    const replacement = {
      id: 'replacement',
      status: 'PLANNED',
      serviceDate: new Date('2026-12-10'),
    };
    const tx = {
      $executeRaw: vi.fn(),
      serviceDayEvent: {
        findUnique: vi
          .fn()
          .mockResolvedValue({
            actorUserId: 'owner',
            fromDate: new Date('2026-11-10'),
            toDate: replacement.serviceDate,
            serviceDay: {
              id: 'original',
              subscriptionId: 'subscription',
              status: 'SKIPPED',
            },
          }),
      },
      subscriptionServiceDay: {
        findUniqueOrThrow: vi.fn().mockResolvedValue(replacement),
      },
    };
    const db = {
      subscription: {
        findFirst: vi.fn().mockResolvedValue({ id: 'subscription' }),
      },
      $transaction: vi.fn(async (callback) => callback(tx)),
    };
    const service = new SubscriptionService(
      db as never,
      {} as never,
      {} as never,
      {} as never,
      {} as never,
    );
    await expect(
      service.skip('owner', 'subscription', {
        serviceDate: '2026-11-10',
        idempotencyKey: 'same-key',
      }),
    ).resolves.toEqual(replacement);
  });

  it('cannot reconcile or return a foreign purchase by a known quote and idempotency key', async () => {
    const db = {
      purchase: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'foreign',
          quoteId: 'known-quote',
          household: { ownerUserId: 'victim' },
          subscription: { id: 'secret' },
        }),
      },
    };
    const service = new PaymentService(
      db as never,
      {} as never,
      {} as never,
      {} as never,
      {} as never,
    );
    await expect(
      service.checkout('attacker', {
        quoteId: 'known-quote',
        idempotencyKey: 'known-key',
        autoRenew: false,
      }),
    ).rejects.toThrow('Purchase not found');
  });
});
