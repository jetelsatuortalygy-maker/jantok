import { createHmac } from 'node:crypto';
import { describe, expect, it, vi } from 'vitest';
import { AuthService } from './auth.service.js';
import { hashPassword } from './password.js';

describe('staff OTP verification', () => {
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
        findFirst: vi.fn().mockResolvedValue(challenge),
        update: vi.fn().mockResolvedValue(challenge),
        updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'staff-1',
          phone,
          passwordHash: await hashPassword('CorrectPassword123!'),
        }),
      },
      employee: { findFirst: vi.fn().mockResolvedValue({ id: 'employee-1' }) },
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

  it('does not let an OTP alone enter an existing staff account', async () => {
    const { service, prisma, phone, code } = await fixture();
    await expect(
      service.verify({ phone, code, deviceId: 'browser' }, '127.0.0.1'),
    ).rejects.toMatchObject({ response: { code: 'STAFF_PASSWORD_REQUIRED' } });
    expect(prisma.otpChallenge.updateMany).toHaveBeenCalledOnce();
    expect(prisma.otpChallenge.update).toHaveBeenCalledOnce();
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('blocks SMS-only staff password reset', async () => {
    const { service, prisma, phone, code } = await fixture();
    await expect(
      service.verify(
        { phone, code, deviceId: 'browser', password: 'AttackerPassword123!' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({
      response: { code: 'STAFF_PASSWORD_RESET_REQUIRES_REVIEW' },
    });
    expect(prisma.$transaction).not.toHaveBeenCalled();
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

  it('counts a wrong code once and does not increment twice', async () => {
    const { service, prisma, phone } = await fixture();
    await expect(
      service.verify(
        { phone, code: '000000', deviceId: 'browser' },
        '127.0.0.1',
      ),
    ).rejects.toMatchObject({ response: { code: 'OTP_INVALID_OR_EXPIRED' } });
    expect(prisma.otpChallenge.updateMany).toHaveBeenCalledOnce();
    expect(prisma.otpChallenge.update).not.toHaveBeenCalled();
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
