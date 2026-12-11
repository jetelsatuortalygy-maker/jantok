import { describe, expect, it, vi } from 'vitest';
import { KitchenService } from './kitchen.service.js';

describe('packing safety gate', () => {
  it('does not mark an unsafe paid order as packed', async () => {
    const updateMany = vi.fn();
    const tx = {
      packingItem: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'item-1',
          packingTask: { status: 'IN_PROGRESS', fulfillmentId: 'day-1' },
        }),
        updateMany,
      },
    };
    const prisma = { $transaction: vi.fn((run) => run(tx)) };
    const safety = {
      assertFulfillment: vi
        .fn()
        .mockRejectedValue(new Error('allergy conflict')),
    };
    const kitchen = new KitchenService(prisma as never, safety as never);
    await expect(
      kitchen.packItem('packer-1', 'item-1', {
        status: 'PACKED',
        expectedVersion: 0,
        idempotencyKey: 'packing-attempt-1',
      } as never),
    ).rejects.toThrow('allergy conflict');
    expect(updateMany).not.toHaveBeenCalled();
  });
});
