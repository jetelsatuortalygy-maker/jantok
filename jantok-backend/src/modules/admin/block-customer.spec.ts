import { describe, expect, it, vi } from 'vitest';
import { AdminGovernanceService } from './admin-governance.service.js';

function fixture(employee: { id: string } | null) {
  const tx = {
    user: {
      update: vi.fn().mockResolvedValue({ id: 'u1', status: 'BLOCKED' }),
    },
    userSession: { updateMany: vi.fn() },
    deviceToken: { updateMany: vi.fn() },
  };
  const prisma = {
    user: {
      findUnique: vi
        .fn()
        .mockResolvedValue({
          id: 'u1',
          phone: '+77010000000',
          status: 'ACTIVE',
        }),
    },
    employee: { findFirst: vi.fn().mockResolvedValue(employee) },
    $transaction: vi.fn((callback: (client: typeof tx) => unknown) =>
      callback(tx),
    ),
  };
  const audit = { record: vi.fn() };
  const service = new AdminGovernanceService(prisma as never, audit as never);
  return { service, prisma, tx };
}

describe('blockCustomer', () => {
  it('refuses to block a staff account', async () => {
    const { service, prisma } = fixture({ id: 'employee-1' });
    await expect(
      service.blockCustomer(
        'admin',
        'emp',
        'u1',
        { blocked: true, reason: 'x' } as never,
        'req',
      ),
    ).rejects.toMatchObject({ response: { code: 'STAFF_ACCOUNT_PROTECTED' } });
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('blocks a customer and revokes sessions and push tokens', async () => {
    const { service, tx } = fixture(null);
    await service.blockCustomer(
      'admin',
      'emp',
      'u1',
      { blocked: true, reason: 'fraud' } as never,
      'req',
    );
    expect(tx.userSession.updateMany).toHaveBeenCalledOnce();
    expect(tx.deviceToken.updateMany).toHaveBeenCalledOnce();
  });
});
