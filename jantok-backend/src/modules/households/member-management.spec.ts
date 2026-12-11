import { describe, expect, it, vi } from 'vitest';
import { HouseholdService } from './household.service.js';
function fixture(subscribed = false) {
  const member = {
    id: 'member',
    householdId: 'owner',
    version: 2,
    firstName: 'A',
    deletedAt: null,
  };
  const db = {
    household: {
      findUnique: vi.fn(async ({ where }: any) => ({ id: where.ownerUserId })),
      update: vi.fn(),
    },
    householdMember: {
      findFirst: vi.fn(async ({ where }: any) =>
        where.householdId === member.householdId ? member : null,
      ),
      findUnique: vi.fn(async () => member),
      findUniqueOrThrow: vi.fn(async () => member),
      updateMany: vi.fn(async ({ where }: any) => ({
        count: where.version === member.version ? 1 : 0,
      })),
      create: vi.fn(),
    },
    subscriptionParticipant: { count: vi.fn(async () => (subscribed ? 1 : 0)) },
    memberProfile: { updateMany: vi.fn() },
    $executeRaw: vi.fn(),
  };
  const prisma = {
    ...db,
    $transaction: (action: (tx: typeof db) => unknown) => action(db),
  };
  return {
    service: new HouseholdService(prisma as never, {} as never, {} as never),
    db,
  };
}
describe('member management boundaries', () => {
  it('rejects editing or removing another household member', async () => {
    const { service, db } = fixture();
    await expect(
      service.updateMember('other', 'member', {
        version: 2,
        firstName: 'Changed',
      }),
    ).rejects.toThrow('Member not found');
    await expect(service.deleteMember('other', 'member', 2)).rejects.toThrow(
      'Member not found',
    );
    expect(db.householdMember.updateMany).not.toHaveBeenCalled();
  });
  it('preserves participants attached to subscription history', async () => {
    const { service, db } = fixture(true);
    await expect(service.deleteMember('owner', 'member', 2)).rejects.toThrow(
      'subscribed',
    );
    await expect(
      service.updateMember('owner', 'member', {
        version: 2,
        birthDate: '2000-01-01',
      }),
    ).rejects.toThrow('subscribed');
    expect(db.householdMember.updateMany).not.toHaveBeenCalled();
  });
  it('rejects stale edits and invalidates completed questionnaire after birth date change', async () => {
    const { service, db } = fixture();
    await expect(
      service.updateMember('owner', 'member', {
        version: 1,
        firstName: 'Changed',
      }),
    ).rejects.toThrow('refresh');
    await service.updateMember('owner', 'member', {
      version: 2,
      birthDate: '2000-01-01',
    });
    expect(db.memberProfile.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { questionnaireCompletedAt: null, version: { increment: 1 } },
      }),
    );
  });
  it('reuses a previously created member only within the owner account', async () => {
    const { service, db } = fixture();
    await service.createMember('owner', {
      clientId: 'member',
      firstName: 'A',
      birthDate: '2000-01-01',
    });
    await expect(
      service.createMember('other', {
        clientId: 'member',
        firstName: 'A',
        birthDate: '2000-01-01',
      }),
    ).rejects.toThrow('unavailable');
    expect(db.householdMember.create).not.toHaveBeenCalled();
  });
});
