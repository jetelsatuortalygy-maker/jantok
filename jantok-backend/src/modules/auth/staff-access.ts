import { randomBytes, randomUUID } from 'node:crypto';
import type { PrismaClient } from '@prisma/client';
import { hashPassword } from './password.js';

/** Session method that opens staff routes; customer sessions never have it. */
export const STAFF_AUTH_METHOD = 'STAFF_PASSWORD';

/** Well-formed hash that no password matches, for phones without one. */
export const ABSENT_PASSWORD_HASH = `scrypt$${'0'.repeat(32)}$${'0'.repeat(128)}`;

const GUESSABLE = /12345|qwerty|йцукен|password|пароль|admin|jantok|zhantok/i;

/** Why the password is too weak for sign-in without a second factor. */
export function staffPasswordProblem(password: string, phone: string) {
  if (password.length < 10) return 'Нужно не меньше 10 символов.';
  if (password.length > 128) return 'Нужно не больше 128 символов.';
  if (!/\p{L}/u.test(password) || !/\d/.test(password))
    return 'Нужны и буквы, и цифры.';
  if (GUESSABLE.test(password) || password.includes(phone.slice(-7)))
    return 'Такой пароль легко угадать.';
  return undefined;
}

/**
 * Makes the phone an active employee with this admin password and signs the
 * employee out of the admin everywhere. The phone must be in E.164 form.
 */
export async function setStaffPassword(
  prisma: PrismaClient,
  phone: string,
  password: string,
  { roleCode, name }: { roleCode?: string; name?: string } = {},
) {
  const [firstName, ...rest] = (name ?? '').trim().split(/\s+/);
  const lastName = rest.join(' ') || 'JanTok';
  const passwordHash = await hashPassword(password);
  return prisma.$transaction(async (tx) => {
    // The admin session belongs to a user account, the same one the person
    // has if they are also a customer.
    const user = await tx.user.upsert({
      where: { phone },
      create: {
        phone,
        firstName: firstName || 'Сотрудник',
        lastName,
        locale: 'ru',
        referralCode: `J${randomBytes(5).toString('hex').toUpperCase()}`,
        household: { create: {} },
      },
      update: firstName ? { firstName, lastName } : {},
    });
    const employee = await tx.employee.upsert({
      where: { phone },
      create: { phone, userId: user.id, status: 'ACTIVE' },
      update: { userId: user.id, status: 'ACTIVE' },
    });
    await tx.staffCredential.upsert({
      where: { employeeId: employee.id },
      create: { employeeId: employee.id, passwordHash },
      update: { passwordHash },
    });
    if (roleCode) {
      const role = await tx.role.findUniqueOrThrow({
        where: { code: roleCode },
      });
      await tx.employeeRole.upsert({
        where: {
          employeeId_roleId: { employeeId: employee.id, roleId: role.id },
        },
        create: { employeeId: employee.id, roleId: role.id },
        update: {},
      });
    }
    await tx.userSession.updateMany({
      where: {
        userId: user.id,
        authMethod: STAFF_AUTH_METHOD,
        revokedAt: null,
      },
      data: { revokedAt: new Date(), revocationReason: 'PASSWORD_RESET' },
    });
    await tx.auditLog.create({
      data: {
        action: 'STAFF_PASSWORD_SET',
        entityType: 'Employee',
        entityId: employee.id,
        newValues: { role: roleCode ?? null },
        requestId: randomUUID(),
      },
    });
    return employee;
  });
}

/** Removes the admin password and ends the employee's admin sessions. */
export async function revokeStaffPassword(prisma: PrismaClient, phone: string) {
  return prisma.$transaction(async (tx) => {
    const employee = await tx.employee.findUnique({ where: { phone } });
    if (!employee) return false;
    const removed = await tx.staffCredential.deleteMany({
      where: { employeeId: employee.id },
    });
    if (!removed.count) return false;
    if (employee.userId)
      await tx.userSession.updateMany({
        where: {
          userId: employee.userId,
          authMethod: STAFF_AUTH_METHOD,
          revokedAt: null,
        },
        data: { revokedAt: new Date(), revocationReason: 'ACCESS_REVOKED' },
      });
    await tx.auditLog.create({
      data: {
        action: 'STAFF_PASSWORD_REVOKED',
        entityType: 'Employee',
        entityId: employee.id,
        requestId: randomUUID(),
      },
    });
    return true;
  });
}
