import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AuthService } from './auth.service.js';
import { MobizonOtpProvider, otpSmsText } from './otp-provider.js';

const reply = (body: unknown) =>
  vi.fn().mockImplementation(async () => new Response(JSON.stringify(body)));

describe('Mobizon SMS codes', () => {
  beforeEach(() => {
    vi.stubEnv('MOBIZON_API_KEY', 'secret-key');
    vi.stubEnv('MOBIZON_SENDER', 'JanTok');
    vi.stubEnv('MOBIZON_API_URL', '');
  });
  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
  });

  it('sends the code from the registered sender', async () => {
    const fetchMock = reply({ code: 0, data: { messageId: 7, status: 2 } });
    vi.stubGlobal('fetch', fetchMock);
    await new MobizonOtpProvider().send('+77011234567', 'c1', '123456');
    const [url, init] = fetchMock.mock.calls[0]!;
    expect(new URL(url).origin + new URL(url).pathname).toBe(
      'https://api.mobizon.kz/service/message/sendsmsmessage',
    );
    expect(new URL(url).searchParams.get('apiKey')).toBe('secret-key');
    expect(Object.fromEntries(init.body)).toMatchObject({
      recipient: '77011234567',
      from: 'JanTok',
      text: otpSmsText('123456'),
    });
  });

  it('omits the sender until moderation is over', async () => {
    vi.stubEnv('MOBIZON_SENDER', '');
    const fetchMock = reply({ code: 0, data: {} });
    vi.stubGlobal('fetch', fetchMock);
    await new MobizonOtpProvider().send('+77011234567', 'c1', '123456');
    expect(fetchMock.mock.calls[0]![1].body.has('from')).toBe(false);
  });

  it('uses the shared sender when ours is not approved', async () => {
    const answers = [
      { code: 1, data: { from: 'not approved' }, message: 'x' },
      { code: 0, data: { messageId: 7, status: 2 } },
    ];
    const fetchMock = vi
      .fn()
      .mockImplementation(
        async () => new Response(JSON.stringify(answers.shift())),
      );
    vi.stubGlobal('fetch', fetchMock);
    await new MobizonOtpProvider().send('+77011234567', 'c1', '123456');
    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(fetchMock.mock.calls[1]![1].body.has('from')).toBe(false);
  });

  it('fits one Cyrillic segment', () => {
    expect(otpSmsText('12345678').length).toBeLessThanOrEqual(70);
  });

  it('separates a bad number from a provider failure', async () => {
    const provider = new MobizonOtpProvider();
    vi.stubGlobal(
      'fetch',
      reply({ code: 1, data: { recipient: 'bad' }, message: 'x' }),
    );
    await expect(
      provider.send('+77011234567', 'c1', '1'),
    ).rejects.toMatchObject({ response: { code: 'INVALID_PHONE' } });
    vi.stubGlobal('fetch', reply({ code: 9, message: 'denied' }));
    await expect(
      provider.send('+77011234567', 'c1', '1'),
    ).rejects.toMatchObject({ response: { code: 'SMS_SEND_FAILED' } });
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('x')));
    await expect(
      provider.send('+77011234567', 'c1', '1'),
    ).rejects.toMatchObject({ response: { code: 'SMS_SEND_FAILED' } });
  });

  it('lets the customer retry at once when the SMS was not sent', async () => {
    vi.stubEnv('OTP_PROVIDER_MODE', 'mobizon');
    vi.stubEnv(
      'OTP_HASH_SECRET',
      'unit-test-otp-secret-at-least-32-characters',
    );
    const otpChallenge = {
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue({ id: 'c1' }),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    };
    const prisma = {
      otpChallenge,
      $transaction: (run: (tx: unknown) => unknown) => run({ otpChallenge }),
    };
    const redis = { incr: vi.fn().mockResolvedValue(1), expire: vi.fn() };
    const send = vi.fn().mockRejectedValue(new Error('down'));
    const service = new AuthService(
      prisma as never,
      redis as never,
      { send } as never,
    );
    await expect(
      service.requestOtp({ phone: '+77011234567', deviceId: 'd' }, '::1'),
    ).rejects.toThrow('down');
    expect(otpChallenge.updateMany).toHaveBeenLastCalledWith({
      where: { id: 'c1' },
      data: { invalidatedAt: expect.any(Date) },
    });
  });
});
