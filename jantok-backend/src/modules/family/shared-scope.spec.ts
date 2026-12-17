import { describe, expect, it, vi } from 'vitest';
import { SubscriptionController } from '../subscriptions/subscription.controller.js';
import { MenuController } from '../menu/menu.controller.js';

const family = (ownerId: string) => ({
  familyOwnerId: vi.fn().mockResolvedValue(ownerId),
});

describe('shared family scope', () => {
  it('hides the owner billing from a co-adult', async () => {
    const current = {
      id: 's1',
      renewalJobs: [{ paymentMethod: { last4: '4242' } }],
    };
    const service = { current: vi.fn().mockResolvedValue(current) };
    const asCoAdult = new SubscriptionController(
      service as never,
      {} as never,
      family('owner') as never,
    );
    expect(await asCoAdult.current({ userId: 'spouse' } as never)).toEqual({
      id: 's1',
    });
    expect(service.current).toHaveBeenCalledWith('owner');
    const asOwner = new SubscriptionController(
      service as never,
      {} as never,
      family('owner') as never,
    );
    expect(await asOwner.current({ userId: 'owner' } as never)).toBe(current);
  });

  it('reads the menu of the shared family', async () => {
    const service = { weekly: vi.fn().mockResolvedValue({ days: [] }) };
    const controller = new MenuController(
      service as never,
      family('owner') as never,
    );
    await controller.weekly({ userId: 'spouse' } as never, {} as never);
    expect(service.weekly).toHaveBeenCalledWith('owner', undefined);
  });
});
