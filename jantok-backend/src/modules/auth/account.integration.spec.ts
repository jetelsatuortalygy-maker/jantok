import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../../database/prisma.service.js';
import { AuditService } from '../audit/audit.service.js';
import { AccountService } from './account.service.js';

describe.skipIf(!process.env.ACCOUNT_TEST_DATABASE_URL)(
  'account deletion with isolated PostgreSQL',
  () => {
    let db: PrismaService;
    let service: AccountService;
    beforeAll(async () => {
      process.env.DATABASE_URL = process.env.ACCOUNT_TEST_DATABASE_URL;
      db = new PrismaService();
      await db.$connect();
      service = new AccountService(db, new AuditService(db));
    });
    afterAll(() => db.$disconnect());

    it('anonymizes the customer and keeps the account unusable', async () => {
      const phone = `+7701${Math.floor(1_000_000 + Math.random() * 8_999_999)}`;
      const user = await db.user.create({
        data: {
          phone,
          firstName: 'Айгуль',
          lastName: 'Серикова',
          household: { create: {} },
        },
        include: { household: true },
      });
      const member = await db.householdMember.create({
        data: { householdId: user.household!.id, firstName: 'Айгуль' },
      });
      await db.householdAddress.create({
        data: {
          householdId: user.household!.id,
          streetAddress: 'Кабанбай батыра 11',
          apartment: '5',
          intercom: '5К',
        },
      });
      const session = await db.userSession.create({
        data: {
          userId: user.id,
          deviceId: 'phone-1',
          refreshTokenHash: `hash-${phone}`,
          expiresAt: new Date(Date.now() + 86_400_000),
        },
      });

      await expect(
        service.deleteAccount(
          { userId: user.id, sessionId: session.id },
          'req-1',
        ),
      ).resolves.toEqual({ deleted: true });

      const after = await db.user.findUniqueOrThrow({ where: { id: user.id } });
      expect(after.status).toBe('DELETED');
      expect(after.phone).not.toBe(phone);
      expect(after.firstName).not.toBe('Айгуль');
      const address = await db.householdAddress.findFirstOrThrow({
        where: { householdId: user.household!.id },
      });
      expect(address.streetAddress).toBe('Удалено');
      expect(address.intercom).toBeNull();
      const memberAfter = await db.householdMember.findUniqueOrThrow({
        where: { id: member.id },
      });
      expect(memberAfter.firstName).toBe('Удалено');
      const sessionAfter = await db.userSession.findUniqueOrThrow({
        where: { id: session.id },
      });
      expect(sessionAfter.revokedAt).not.toBeNull();
      // The phone number can register again as a new customer.
      await expect(
        db.user.create({ data: { phone, firstName: 'A', lastName: 'B' } }),
      ).resolves.toBeTruthy();
    });

    it('refuses while a subscription is open', async () => {
      const user = await db.user.create({
        data: {
          phone: `+7702${Math.floor(1_000_000 + Math.random() * 8_999_999)}`,
          firstName: 'A',
          lastName: 'B',
          household: { create: {} },
        },
        include: { household: true },
      });
      const count = db.subscription.count;
      db.subscription.count = (async () => 1) as never;
      await expect(
        service.deleteAccount({ userId: user.id, sessionId: 's' }, 'req-2'),
      ).rejects.toMatchObject({
        response: { code: 'ACTIVE_SUBSCRIPTION_EXISTS' },
      });
      db.subscription.count = count;
    });
  },
);
