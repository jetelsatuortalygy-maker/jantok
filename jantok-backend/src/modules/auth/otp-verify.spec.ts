import { createHmac } from 'node:crypto';
import { describe, expect, it, vi } from 'vitest';
import { AuthService } from './auth.service.js';

describe('OTP verification', () => {
  async function fixture() {
    process.env.OTP_HASH_SECRET = 'unit-test-otp-secret-at-least-32-characters';
    const phone = '+77000000003';
    const code = '123456';
    const challenge = {
      id: 'challenge-1',
      codeHash: createHmac('sha256', process.env.OTP_HASH_SECRET)
        .update(`${phone}:${code}`)
        .digest('hex'),
      expiresAt: new Date(Date.now() + 60_000),
      attempts: 0,
      maxAttempts: 5,
    };
    const prisma = {
      otpChallenge: {
        findMany: vi.fn().mockResolvedValue([challenge]),
        updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'staff-1',
          phone,
          referralCode: 'J1',
        }),
      },
      $transaction: vi.fn(),
    };
    const redis = {
      incr: vi.fn().mockResolvedValue(1),
      expire: vi.fn().mockResolvedValue(1),
    };
    const service = new AuthService(
      prisma as never,
      redis as never,
      {} as never,
    );
    return { service, prisma, code, phone };
  }

  it('gives an employee an ordinary customer session', async () => {
    const { service, prisma, phone, code } = await fixture();
    const create = vi.fn().mockResolvedValue({ id: 'session-1' });
    prisma.$transaction.mockImplementation((run: (tx: unknown) => unknown) =>
      run({
        otpChallenge: { updateMany: async () => ({ count: 1 }) },
        user: { update: vi.fn() },
        userSession: { updateMany: vi.fn(), create },
      }),
    );
    process.env.JWT_ACCESS_SECRET = 'unit-test-access-secret-32-characters';
    process.env.JWT_REFRESH_SECRET = 'unit-test-refresh-secret-32-characters';
    await service.verify({ phone, code, deviceId: 'phone' }, '127.0.0.1');
    expect(create.mock.calls[0][0].data.authMethod).toBe('OTP');
  });

  it('reserves the attempt atomically before comparing the code', async () => {
    const { service, prisma, phone } = await fixture();
    prisma.otpChallenge.updateMany.mockResolvedValue({ count: 0 });
    await expect(
      service.verify(
        { phone, code: '000000', deviceId: 'browser' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({ response: { code: 'OTP_INVALID_OR_EXPIRED' } });
    const reservation = prisma.otpChallenge.updateMany.mock.calls[0][0];
    expect(reservation.where.attempts).toEqual({ lt: 5 });
    expect(reservation.data).toEqual({ attempts: { increment: 1 } });
    expect(prisma.user.findUnique).not.toHaveBeenCalled();
  });

  it('accepts an earlier code that arrived late', async () => {
    const { service, prisma, phone, code } = await fixture();
    const [earlier] = await prisma.otpChallenge.findMany();
    prisma.otpChallenge.findMany.mockResolvedValue([
      { ...earlier, id: 'challenge-2', codeHash: 'ab'.repeat(32) },
      earlier,
    ]);
    const consume = vi.fn().mockResolvedValue({ count: 1 });
    prisma.$transaction.mockImplementation((run: (tx: unknown) => unknown) =>
      run({
        otpChallenge: { updateMany: consume },
        user: { update: vi.fn() },
        userSession: {
          updateMany: vi.fn(),
          create: vi.fn().mockResolvedValue({ id: 'session-1' }),
        },
      }),
    );
    await service.verify(
      { phone, code, deviceId: 'phone', challengeId: 'challenge-2' },
      '127.0.0.1',
    );
    // The guess counts on the newest challenge, the matching one is consumed.
    expect(prisma.otpChallenge.updateMany.mock.calls[0][0].where.id).toBe(
      'challenge-2',
    );
    expect(consume.mock.calls[0]![0].where.id).toBe('challenge-1');
    expect(consume.mock.calls[1]![0].data).toHaveProperty('invalidatedAt');
  });

  it('counts a wrong code once and does not increment twice', async () => {
    const { service, prisma, phone } = await fixture();
    await expect(
      service.verify(
        { phone, code: '000000', deviceId: 'browser' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({ response: { code: 'OTP_INVALID_OR_EXPIRED' } });
    expect(prisma.otpChallenge.updateMany).toHaveBeenCalledOnce();
  });

  it('accepts only Kazakhstan phone numbers', async () => {
    const { service } = await fixture();
    await expect(
      service.verify(
        { phone: '+447911123456', code: '123456', deviceId: 'browser' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({
      response: { code: 'PHONE_COUNTRY_NOT_SUPPORTED' },
    });
    await expect(
      service.verify(
        { phone: '+79161234567', code: '123456', deviceId: 'browser' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({
      response: { code: 'PHONE_COUNTRY_NOT_SUPPORTED' },
    });
  });
});
