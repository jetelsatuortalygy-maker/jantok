import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../../database/prisma.service.js';
import { AuditService } from '../audit/audit.service.js';
import { FamilyAccessService } from './family-access.service.js';

const randomPhone = () =>
  `+7701${Math.floor(1_000_000 + Math.random() * 8_999_999)}`;

describe.skipIf(!process.env.FAMILY_TEST_DATABASE_URL)(
  'second adult access with isolated PostgreSQL',
  () => {
    let db: PrismaService;
    let family: FamilyAccessService;
    const customer = (phone = randomPhone()) =>
      db.user.create({
        data: {
          phone,
          firstName: 'Тест',
          lastName: 'Тестов',
          household: { create: {} },
        },
        include: { household: true },
      });
    beforeAll(async () => {
      process.env.DATABASE_URL = process.env.FAMILY_TEST_DATABASE_URL;
      db = new PrismaService();
      await db.$connect();
      family = new FamilyAccessService(db, new AuditService(db));
    });
    afterAll(() => db.$disconnect());

    it('shares the family only after the invited phone accepts', async () => {
      const owner = await customer();
      const spouse = await customer();
      const stranger = await customer();
      expect(await family.familyOwnerId(spouse.id)).toBe(spouse.id);

      const invite = await family.invite(owner.id, spouse.phone, 'r1');
      // Same phone twice returns the same invitation.
      expect((await family.invite(owner.id, spouse.phone, 'r2')).id).toBe(
        invite.id,
      );
      expect(await family.familyOwnerId(spouse.id)).toBe(spouse.id);
      await expect(
        family.accept(stranger.id, invite.id, 'r3'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_NOT_FOUND' } });
      expect(await family.invitations(spouse.id)).toHaveLength(1);

      await family.accept(spouse.id, invite.id, 'r4');
      expect(await family.familyOwnerId(spouse.id)).toBe(owner.id);
      expect(await family.role(spouse.id)).toBe('CO_ADULT');
      expect(await family.familyOwnerId(owner.id)).toBe(owner.id);
      // A co-adult cannot invite more people into someone else's family.
      await expect(
        family.invite(spouse.id, stranger.phone, 'r5'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_CANNOT_INVITE' } });
      await expect(
        family.invite(owner.id, stranger.phone, 'r6'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_LIMIT_REACHED' } });

      await family.revoke(owner.id, invite.id, 'r7');
      expect(await family.familyOwnerId(spouse.id)).toBe(spouse.id);
      await expect(
        family.accept(spouse.id, invite.id, 'r8'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_NOT_FOUND' } });
    });

    it('refuses self invites, foreign revokes and blocked owners', async () => {
      const owner = await customer();
      const spouse = await customer();
      const other = await customer();
      await expect(
        family.invite(owner.id, owner.phone, 'r1'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_SELF_INVITE' } });
      const invite = await family.invite(owner.id, spouse.phone, 'r2');
      await expect(
        family.revoke(other.id, invite.id, 'r3'),
      ).rejects.toMatchObject({ response: { code: 'CO_ADULT_NOT_FOUND' } });
      await family.accept(spouse.id, invite.id, 'r4');
      await db.user.update({
        where: { id: owner.id },
        data: { status: 'BLOCKED' },
      });
      expect(await family.familyOwnerId(spouse.id)).toBe(spouse.id);
      await family.leave(spouse.id, 'r5');
      const row = await db.householdCoAdult.findUniqueOrThrow({
        where: { id: invite.id },
      });
      expect(row.status).toBe('REVOKED');
    });
  },
);
