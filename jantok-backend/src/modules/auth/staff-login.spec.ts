import { beforeEach, describe, expect, it, vi } from 'vitest';
import { AuthService } from './auth.service.js';
import { hashPassword } from './password.js';
import { staffPasswordProblem } from './staff-access.js';

const phone = '+77011234567';
const password = 'Sary-Arka-58';

async function fixture(
  change: Partial<{
    status: string;
    userStatus: string;
    noPassword: true;
  }> = {},
) {
  const create = vi.fn().mockResolvedValue({ id: 'session-1' });
  const employee = {
    id: 'employee-1',
    status: change.status ?? 'ACTIVE',
    credential: change.noPassword
      ? null
      : { passwordHash: await hashPassword(password) },
    user: {
      id: 'user-1',
      phone,
      status: change.userStatus ?? 'ACTIVE',
      // The same person's password in the customer app.
      passwordHash: await hashPassword('Customer-App-77'),
    },
  };
  const prisma = {
    employee: {
      findUnique: vi.fn(async ({ where }: { where: { phone: string } }) =>
        where.phone === phone ? employee : null,
      ),
    },
    $transaction: vi.fn((run: (tx: unknown) => unknown) =>
      run({ userSession: { updateMany: vi.fn(), create } }),
    ),
  };
  const counts = new Map<string, number>();
  const redis = {
    incr: async (key: string) => {
      counts.set(key, (counts.get(key) ?? 0) + 1);
      return counts.get(key);
    },
    expire: async () => 1,
    ttl: async () => 1800,
  };
  const service = new AuthService(prisma as never, redis as never, {} as never);
  const login = (value: string, from = '10.0.0.1', who = phone) =>
    service.staffLogin(
      { phone: who, password: value, deviceId: 'browser' },
      from,
    );
  return { login, create, prisma };
}

describe('staff sign-in without SMS', () => {
  beforeEach(() => {
    vi.stubEnv('OTP_HASH_SECRET', 'h'.repeat(32));
    vi.stubEnv('JWT_ACCESS_SECRET', 'a'.repeat(32));
    vi.stubEnv('JWT_REFRESH_SECRET', 'r'.repeat(32));
    vi.stubEnv('STAFF_LOGIN_RATE_LIMIT_PER_IP', '3');
    vi.stubEnv('STAFF_LOGIN_RATE_LIMIT_PER_PHONE', '5');
    return () => vi.unstubAllEnvs();
  });

  it('opens a staff session with the phone and password', async () => {
    const { login, create } = await fixture();
    await expect(login(password)).resolves.toMatchObject({
      user: { id: 'user-1' },
    });
    expect(create.mock.calls[0][0].data.authMethod).toBe('STAFF_PASSWORD');
  });

  it.each([
    ['a wrong password', {}, 'Wrong-Password-1', phone],
    ['the customer app password', {}, 'Customer-App-77', phone],
    ['an unknown phone', {}, password, '+77019999999'],
    ['a suspended employee', { status: 'SUSPENDED' }, password, phone],
    ['a blocked account', { userStatus: 'BLOCKED' }, password, phone],
    ['an employee without a password', { noPassword: true }, password, phone],
  ] as const)('refuses %s with one answer', async (_, change, value, who) => {
    const { login, create } = await fixture(change);
    await expect(login(value, '10.0.0.1', who)).rejects.toMatchObject({
      response: { code: 'INVALID_CREDENTIALS' },
    });
    expect(create).not.toHaveBeenCalled();
  });

  it('stops guessing from one address and leaves the owner able to sign in', async () => {
    const { login, prisma } = await fixture();
    for (let attempt = 0; attempt < 3; attempt++)
      await expect(login('Wrong-Password-1')).rejects.toMatchObject({
        status: 401,
      });
    for (let attempt = 0; attempt < 10; attempt++)
      await expect(login(password)).rejects.toMatchObject({ status: 429 });
    expect(prisma.employee.findUnique).toHaveBeenCalledTimes(3);
    await expect(login(password, '10.0.0.2')).resolves.toBeDefined();
  });

  it('stops guessing one phone from many addresses', async () => {
    const { login } = await fixture();
    for (let attempt = 0; attempt < 5; attempt++)
      await expect(
        login('Wrong-Password-1', `10.0.1.${attempt}`),
      ).rejects.toMatchObject({ status: 401 });
    await expect(login(password, '10.0.1.99')).rejects.toMatchObject({
      status: 429,
    });
  });
});

describe('staff password rules', () => {
  it.each([
    'Short-1',
    'only-letters-here',
    '908172635409',
    'Jantok2026!',
    'qwerty-990011',
    'home-1234567-key',
  ])('rejects %s', (value) => {
    expect(staffPasswordProblem(value, phone)).toBeTruthy();
  });
  it.each([password, 'қарлығаш 2047 ұя'])('accepts %s', (value) => {
    expect(staffPasswordProblem(value, phone)).toBeUndefined();
  });
});
