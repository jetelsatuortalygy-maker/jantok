import { describe, expect, it } from 'vitest';
import { normalizeAddress, selfReferralReason } from './referral-fraud.js';

type Session = { userId: string; deviceId: string };
type Card = {
  householdId: string;
  providerCustomerRef: string | null;
  brand: string | null;
  last4: string | null;
  expiryMonth: number | null;
  expiryYear: number | null;
};
type Address = {
  householdId: string;
  streetAddress: string;
  apartment: string | null;
};

function fakeTx(data: {
  sessions?: Session[];
  cards?: Card[];
  addresses?: Address[];
}) {
  const sessions = data.sessions ?? [];
  return {
    userSession: {
      findMany: async ({ where }: { where: { userId: string } }) =>
        sessions.filter((item) => item.userId === where.userId),
      count: async ({
        where,
      }: {
        where: { userId: string; deviceId: { in: string[] } };
      }) =>
        sessions.filter(
          (item) =>
            item.userId === where.userId &&
            where.deviceId.in.includes(item.deviceId),
        ).length,
    },
    paymentMethod: { findMany: async () => data.cards ?? [] },
    householdAddress: { findMany: async () => data.addresses ?? [] },
  } as never;
}

const ids = {
  referrerUserId: 'u1',
  inviteeUserId: 'u2',
  referrerHouseholdId: 'h1',
  inviteeHouseholdId: 'h2',
};
const card = (householdId: string, last4 = '4242'): Card => ({
  householdId,
  providerCustomerRef: null,
  brand: 'VISA',
  last4,
  expiryMonth: 12,
  expiryYear: 2029,
});

describe('selfReferralReason', () => {
  it('accepts unrelated families', async () => {
    const tx = fakeTx({
      sessions: [
        { userId: 'u1', deviceId: 'phone-a' },
        { userId: 'u2', deviceId: 'phone-b' },
      ],
      cards: [card('h1'), card('h2', '1111')],
      addresses: [
        {
          householdId: 'h1',
          streetAddress: 'Кабанбай батыра 11',
          apartment: '5',
        },
        {
          householdId: 'h2',
          streetAddress: 'Кабанбай батыра 11',
          apartment: '6',
        },
      ],
    });
    await expect(selfReferralReason(tx, ids)).resolves.toBeNull();
  });

  it('rejects a shared device', async () => {
    const tx = fakeTx({
      sessions: [
        { userId: 'u1', deviceId: 'phone-a' },
        { userId: 'u2', deviceId: 'phone-a' },
      ],
    });
    await expect(selfReferralReason(tx, ids)).resolves.toBe('SAME_DEVICE');
  });

  it('rejects the same card', async () => {
    const tx = fakeTx({ cards: [card('h1'), card('h2')] });
    await expect(selfReferralReason(tx, ids)).resolves.toBe('SAME_CARD');
  });

  it('rejects the same address written differently', async () => {
    const tx = fakeTx({
      addresses: [
        {
          householdId: 'h1',
          streetAddress: 'ул. Кабанбай батыра, 11',
          apartment: 'кв. 5',
        },
        {
          householdId: 'h2',
          streetAddress: 'Кабанбай батыра 11',
          apartment: '5',
        },
      ],
    });
    await expect(selfReferralReason(tx, ids)).resolves.toBe('SAME_ADDRESS');
  });

  it('normalizes address punctuation and prefixes', () => {
    expect(normalizeAddress('пр. Мангилик Ел, 55/1', 'кв 10')).toBe(
      normalizeAddress('Мангилик Ел 55 1', '10'),
    );
  });
});
