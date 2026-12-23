import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../../database/prisma.service.js';
import { AuthService } from './auth.service.js';
import { revokeStaffPassword, setStaffPassword } from './staff-access.js';

describe.skipIf(!process.env.ACCOUNT_TEST_DATABASE_URL)(
  'staff password with isolated PostgreSQL',
  () => {
    let db: PrismaService;
    let service: AuthService;
    beforeAll(async () => {
      process.env.DATABASE_URL = process.env.ACCOUNT_TEST_DATABASE_URL;
      process.env.OTP_HASH_SECRET ??= 'h'.repeat(32);
      process.env.JWT_ACCESS_SECRET ??= 'a'.repeat(32);
      process.env.JWT_REFRESH_SECRET ??= 'r'.repeat(32);
      db = new PrismaService();
      await db.$connect();
      const redis = { incr: async () => 1, expire: async () => 1 };
      service = new AuthService(db, redis as never, {} as never);
    });
    afterAll(() => db.$disconnect());

    it('signs in, and a new or revoked password ends open sessions', async () => {
      const phone = `+7701${Math.floor(1_000_000 + Math.random() * 8_999_999)}`;
      const login = (password: string) =>
        service.staffLogin(
          { phone, password, deviceId: 'browser' },
          '127.0.0.1',
        );
      const open = () =>
        db.userSession.count({ where: { user: { phone }, revokedAt: null } });

      await setStaffPassword(db, phone, 'Sary-Arka-58', { name: 'Айгуль' });
      await login('Sary-Arka-58');
      expect(await open()).toBe(1);

      await setStaffPassword(db, phone, 'Tulpar-4477');
      expect(await open()).toBe(0);
      await expect(login('Sary-Arka-58')).rejects.toMatchObject({
        status: 401,
      });
      await expect(login('Tulpar-4477')).resolves.toMatchObject({
        user: { firstName: 'Айгуль' },
      });

      expect(await revokeStaffPassword(db, phone)).toBe(true);
      expect(await open()).toBe(0);
      await expect(login('Tulpar-4477')).rejects.toMatchObject({ status: 401 });
      expect(await revokeStaffPassword(db, phone)).toBe(false);
    });
  },
);
