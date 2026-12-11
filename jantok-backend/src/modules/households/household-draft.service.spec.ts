import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { HouseholdDraftService } from './household-draft.service.js';

function fixture() {
  const rows = new Map<string, any>();
  const tx = {
    $executeRaw: vi.fn(async () => 1),
    householdMember: {
      findFirst: vi.fn(async ({ where }: any) =>
        where.id === `member-${where.householdId}` ? { id: where.id } : null,
      ),
    },
    householdOnboardingDraft: {
      findUnique: vi.fn(
        async ({ where }: any) => rows.get(where.householdId) ?? null,
      ),
      upsert: vi.fn(async ({ where, create, update }: any) => {
        const row = {
          ...(rows.get(where.householdId) ?? create),
          ...update,
          updatedAt: new Date(),
        };
        rows.set(where.householdId, row);
        return row;
      }),
      delete: vi.fn(async ({ where }: any) => rows.delete(where.householdId)),
    },
  };
  const prisma = {
    ...tx,
    household: {
      findFirst: vi.fn(async ({ where }: any) => ({ id: where.ownerUserId })),
    },
    $transaction: (action: (db: typeof tx) => Promise<unknown>) => action(tx),
  };
  return { service: new HouseholdDraftService(prisma as never), rows };
}
beforeEach(() => vi.stubEnv('PII_ENCRYPTION_KEY', '01'.repeat(32)));
afterEach(() => vi.unstubAllEnvs());
describe('server onboarding drafts', () => {
  it('persists encrypted answers, restores them to the owner, and isolates another account', async () => {
    const { service, rows } = fixture();
    const saved = await service.save('family-a', {
      expectedVersion: 0,
      step: 'ALLERGIES',
      currentMemberId: 'member-family-a',
      payload: { weight: 71, allergies: ['milk'] },
    });
    expect(saved.version).toBe(1);
    expect(rows.get('family-a').encryptedPayload).not.toContain('milk');
    expect((await service.get('family-a')).payload).toEqual({
      weight: 71,
      allergies: ['milk'],
    });
    expect((await service.get('family-b')).payload).toEqual({});
    await expect(
      service.save('family-b', {
        expectedVersion: 0,
        step: 'ALLERGIES',
        currentMemberId: 'member-family-a',
        payload: {},
      }),
    ).rejects.toThrow('Member not found');
  });
  it('rejects stale writers and stale deletion without losing newer answers', async () => {
    const { service } = fixture();
    await service.save('family-a', {
      expectedVersion: 0,
      step: 'PARAMETERS',
      payload: { weight: 71 },
    });
    await service.save('family-a', {
      expectedVersion: 1,
      step: 'GOAL',
      payload: { weight: 72 },
    });
    await expect(
      service.save('family-a', {
        expectedVersion: 1,
        step: 'GOAL',
        payload: { weight: 99 },
      }),
    ).rejects.toThrow('newer');
    await expect(service.remove('family-a', 1)).rejects.toThrow('newer');
    expect((await service.get('family-a')).payload).toEqual({ weight: 72 });
    await service.remove('family-a', 2);
    expect((await service.get('family-a')).version).toBe(0);
  });
  it('does not store credentials or oversized snapshots', async () => {
    const { service } = fixture();
    await expect(
      service.save('a', {
        expectedVersion: 0,
        step: 'FAMILY',
        payload: { password: 'secret' },
      }),
    ).rejects.toThrow('Unsupported');
    await expect(
      service.save('a', {
        expectedVersion: 0,
        step: 'FAMILY',
        payload: { text: 'x'.repeat(65537) },
      }),
    ).rejects.toThrow('too large');
  });
});
