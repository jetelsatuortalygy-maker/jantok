import type { Prisma } from '@prisma/client';

type Tx = Pick<
  Prisma.TransactionClient,
  'userSession' | 'paymentMethod' | 'householdAddress'
>;

export type SelfReferralReason = 'SAME_DEVICE' | 'SAME_CARD' | 'SAME_ADDRESS';

export function normalizeAddress(street: string, apartment?: string | null) {
  const prefixes = new Set([
    'ул',
    'улица',
    'пр',
    'проспект',
    'пр-т',
    'мкр',
    'микрорайон',
    'д',
    'дом',
    'кв',
    'квартира',
  ]);
  const clean = (value: string) =>
    value
      .toLowerCase()
      .replace(/ё/g, 'е')
      .replace(/[.,;:"'«»()\-–—/\\#№]/g, ' ')
      .split(/\s+/)
      .filter((word) => word && !prefixes.has(word))
      .join(' ');
  return `${clean(street)}|${clean(apartment ?? '')}`;
}

/**
 * Returns why a referral looks like the same family inviting itself, or null.
 * Signals: a shared device, the same card (brand, last 4 digits, expiry),
 * or the same delivery address.
 */
export async function selfReferralReason(
  tx: Tx,
  input: {
    referrerUserId: string;
    inviteeUserId: string;
    referrerHouseholdId?: string;
    inviteeHouseholdId: string;
  },
): Promise<SelfReferralReason | null> {
  if (input.referrerUserId === input.inviteeUserId) return 'SAME_DEVICE';

  const inviteeDevices = await tx.userSession.findMany({
    where: { userId: input.inviteeUserId },
    select: { deviceId: true },
    distinct: ['deviceId'],
  });
  if (inviteeDevices.length) {
    const shared = await tx.userSession.count({
      where: {
        userId: input.referrerUserId,
        deviceId: { in: inviteeDevices.map((item) => item.deviceId) },
      },
    });
    if (shared > 0) return 'SAME_DEVICE';
  }

  if (!input.referrerHouseholdId) return null;

  const cards = await tx.paymentMethod.findMany({
    where: {
      householdId: {
        in: [input.referrerHouseholdId, input.inviteeHouseholdId],
      },
    },
    select: {
      householdId: true,
      providerCustomerRef: true,
      brand: true,
      last4: true,
      expiryMonth: true,
      expiryYear: true,
    },
  });
  const cardKeys = (householdId: string) =>
    new Set(
      cards
        .filter((card) => card.householdId === householdId)
        .flatMap((card) => [
          ...(card.providerCustomerRef
            ? [`customer:${card.providerCustomerRef}`]
            : []),
          ...(card.last4 && card.expiryMonth && card.expiryYear
            ? [
                `card:${card.brand ?? ''}:${card.last4}:${card.expiryMonth}:${card.expiryYear}`,
              ]
            : []),
        ]),
    );
  const referrerCards = cardKeys(input.referrerHouseholdId);
  for (const key of cardKeys(input.inviteeHouseholdId))
    if (referrerCards.has(key)) return 'SAME_CARD';

  const addresses = await tx.householdAddress.findMany({
    where: {
      householdId: {
        in: [input.referrerHouseholdId, input.inviteeHouseholdId],
      },
    },
    select: { householdId: true, streetAddress: true, apartment: true },
  });
  const referrerAddresses = new Set(
    addresses
      .filter((item) => item.householdId === input.referrerHouseholdId)
      .map((item) => normalizeAddress(item.streetAddress, item.apartment)),
  );
  for (const item of addresses)
    if (
      item.householdId === input.inviteeHouseholdId &&
      referrerAddresses.has(
        normalizeAddress(item.streetAddress, item.apartment),
      )
    )
      return 'SAME_ADDRESS';

  return null;
}
