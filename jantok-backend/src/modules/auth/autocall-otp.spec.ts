import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AutocallOtpProvider } from './otp-provider.js';

const answer = (status: number, body: unknown) =>
  vi
    .fn()
    .mockImplementation(
      async () => new Response(JSON.stringify(body), { status }),
    );

describe('AutoCall SMS codes', () => {
  beforeEach(() => {
    vi.stubEnv('AUTOCALL_API_KEY', 'secret-key');
    vi.stubEnv('AUTOCALL_API_URL', '');
  });
  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
  });
  const send = () =>
    new AutocallOtpProvider().send('+77051234567', 'c1', '123456');

  it('sends our own code with the brand name', async () => {
    const fetchMock = answer(201, { status: 'sent' });
    vi.stubGlobal('fetch', fetchMock);
    await send();
    const [url, init] = fetchMock.mock.calls[0]!;
    expect(url).toBe('https://autocall.kz/api/v1/otp/sms');
    expect(init.headers.Authorization).toBe('Bearer secret-key');
    expect(JSON.parse(init.body)).toMatchObject({
      number: '+77051234567',
      code: '123456',
      brand: 'JanTok',
    });
  });

  it('separates a bad number from a provider failure', async () => {
    vi.stubGlobal('fetch', answer(422, { error: 'number_blocked' }));
    await expect(send()).rejects.toMatchObject({
      response: { code: 'INVALID_PHONE' },
    });
    for (const failure of [
      answer(401, { message: 'Unauthenticated' }),
      vi.fn().mockRejectedValue(new TypeError('x')),
    ]) {
      vi.stubGlobal('fetch', failure);
      await expect(send()).rejects.toMatchObject({
        response: { code: 'SMS_SEND_FAILED' },
      });
    }
  });
});
