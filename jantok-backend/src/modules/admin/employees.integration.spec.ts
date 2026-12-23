import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../../database/prisma.service.js';
import { AuditService } from '../audit/audit.service.js';
import { AuthService } from '../auth/auth.service.js';
import { setStaffPassword } from '../auth/staff-access.js';
import { AdminGovernanceService } from './admin-governance.service.js';

describe.skipIf(!process.env.ACCOUNT_TEST_DATABASE_URL)(
  'employees with isolated PostgreSQL',
  () => {
    let db: PrismaService;
    let staff: AdminGovernanceService;
    let auth: AuthService;
    let actor: { userId: string; employeeId: string; requestId: string };
    const newPhone = () =>
      `+7702${Math.floor(1_000_000 + Math.random() * 8_999_999)}`;
    const login = (phone: string, password: string) =>
      auth.staffLogin({ phone, password, deviceId: 'browser' }, '127.0.0.1');
    const state = (id: string) =>
      db.employee.findUniqueOrThrow({
        where: { id },
        include: { roles: { include: { role: true } } },
      });

    beforeAll(async () => {
      process.env.DATABASE_URL = process.env.ACCOUNT_TEST_DATABASE_URL;
      process.env.OTP_HASH_SECRET ??= 'h'.repeat(32);
      process.env.JWT_ACCESS_SECRET ??= 'a'.repeat(32);
      process.env.JWT_REFRESH_SECRET ??= 'r'.repeat(32);
      db = new PrismaService();
      await db.$connect();
      for (const code of ['SUPER_ADMIN', 'SUPPORT', 'KITCHEN_WORKER'])
        await db.role.upsert({
          where: { code },
          create: { code, name: code },
          update: {},
        });
      staff = new AdminGovernanceService(db, new AuditService(db));
      const redis = { incr: async () => 1, expire: async () => 1 };
      auth = new AuthService(db, redis as never, {} as never);
      const owner = await setStaffPassword(db, newPhone(), 'Sary-Arka-58', {
        roleCode: 'SUPER_ADMIN',
      });
      actor = {
        userId: owner.userId!,
        employeeId: owner.id,
        requestId: 'test',
      };
    });
    afterAll(() => db.$disconnect());

    it('creates an employee who signs in, then changes role and access', async () => {
      const phone = newPhone();
      const dto = {
        phone,
        name: 'Айгуль Серикова',
        roleCode: 'SUPPORT',
        password: 'Tulpar-4477',
      };
      const { id } = await staff.createEmployee(actor, dto);
      await expect(login(phone, dto.password)).resolves.toMatchObject({
        user: { firstName: 'Айгуль', lastName: 'Серикова' },
      });
      await expect(staff.createEmployee(actor, dto)).rejects.toMatchObject({
        response: { code: 'EMPLOYEE_EXISTS' },
      });

      await staff.updateEmployee(actor, id, { roleCode: 'KITCHEN_WORKER' });
      expect((await state(id)).roles.map((item) => item.role.code)).toEqual([
        'KITCHEN_WORKER',
      ]);

      await staff.updateEmployee(actor, id, { status: 'SUSPENDED' });
      expect(
        await db.userSession.count({
          where: { user: { phone }, revokedAt: null },
        }),
      ).toBe(0);
      await staff.updateEmployee(actor, id, { password: 'Kobyz-9081' });
      expect((await state(id)).status).toBe('SUSPENDED');
      await expect(login(phone, 'Kobyz-9081')).rejects.toMatchObject({
        status: 401,
      });
      await staff.updateEmployee(actor, id, { status: 'ACTIVE' });
      await expect(login(phone, 'Kobyz-9081')).resolves.toBeDefined();
      await expect(login(phone, dto.password)).rejects.toMatchObject({
        status: 401,
      });
    });

    it('changes nothing when the password is weak', async () => {
      const phone = newPhone();
      await expect(
        staff.createEmployee(actor, {
          phone,
          name: 'Айгуль',
          roleCode: 'SUPPORT',
          password: '12345',
        }),
      ).rejects.toMatchObject({ response: { code: 'STAFF_PASSWORD_WEAK' } });
      expect(await db.employee.count({ where: { phone } })).toBe(0);
    });

    it.each([{ roleCode: 'SUPPORT' }, { status: 'SUSPENDED' as const }])(
      'does not let an owner lock themselves out with %o',
      async (change) => {
        await expect(
          staff.updateEmployee(actor, actor.employeeId, change),
        ).rejects.toMatchObject({ response: { code: 'OWN_ACCESS_PROTECTED' } });
      },
    );
  },
);
