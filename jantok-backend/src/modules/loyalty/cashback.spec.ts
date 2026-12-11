import { describe, expect, it, vi } from 'vitest';
import { LoyaltyService } from './loyalty.service.js';

function ledger() {
  const entries = new Map<string, any>();
  const tx = {
    loyaltySettings: {
      findFirst: vi
        .fn()
        .mockResolvedValue({ version: 2, cashbackBonusBps: 1000 }),
    },
    bonusLedgerEntry: {
      upsert: vi.fn(async ({ where, create }: any) => {
        if (!entries.has(where.idempotencyKey))
          entries.set(where.idempotencyKey, {
            id: where.idempotencyKey,
            ...create,
          });
        return entries.get(where.idempotencyKey);
      }),
      findUnique: vi.fn(async ({ where }: any) => {
        const entry = entries.get(where.idempotencyKey);
        return (
          entry && {
            ...entry,
            reversals: [...entries.values()].filter(
              (r) => r.reversalOfId === entry.id,
            ),
          }
        );
      }),
    },
  };
  return {
    tx,
    entries,
    service: new LoyaltyService({} as never, {} as never, {} as never),
  };
}

describe('cashback earned only on confirmed cash', () => {
  it('credits each purchase once, floors integer ten percent and gives none on bonus-only purchases', async () => {
    const { tx, entries, service } = ledger();
    await service.creditCashback(
      tx as never,
      'family',
      'purchase:p1',
      350000,
      'p1',
    );
    await service.creditCashback(
      tx as never,
      'family',
      'purchase:p1',
      350000,
      'p1',
    );
    await service.creditCashback(tx as never, 'family', 'change:c1', 899);
    await service.creditCashback(tx as never, 'family', 'change:bonus-only', 0);
    expect([...entries.values()].map((e) => e.amountKzt)).toEqual([35000, 89]);
    expect(entries.size).toBe(2);
  });
  it('reverses cashback proportionally to cumulative cash refunded without duplicates or rounding drift', async () => {
    const { tx, entries, service } = ledger();
    await service.creditCashback(
      tx as never,
      'family',
      'recurring-addon:p1',
      899,
    );
    await service.reverseCashback(
      tx as never,
      'recurring-addon:p1',
      300,
      899,
      'r1',
    );
    await service.reverseCashback(
      tx as never,
      'recurring-addon:p1',
      300,
      899,
      'r1',
    );
    await service.reverseCashback(
      tx as never,
      'recurring-addon:p1',
      899,
      899,
      'r2',
    );
    const reversals = [...entries.values()].filter(
      (e) => e.type === 'REVERSAL',
    );
    expect(reversals.map((e) => e.amountKzt)).toEqual([29, 60]);
    expect(reversals.reduce((sum, e) => sum + e.amountKzt, 0)).toBe(89);
  });
});
