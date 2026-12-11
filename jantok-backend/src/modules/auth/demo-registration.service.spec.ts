import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { DemoRegistrationService } from './demo-registration.service.js';

function fixture(existing = new Set<string>(), employees = new Set<string>()) {
  const entries = new Map<string, string>();
  const redis = {
    get: vi.fn(async (key: string) => entries.get(key) ?? null),
    set: vi.fn(async (key: string, value: string, ...options: unknown[]) => {
      if (options.includes('NX') && entries.has(key)) return null;
      entries.set(key, value);
      return 'OK';
    }),
    incr: vi.fn(async (key: string) => {
      const count = Number(entries.get(key) ?? 0) + 1;
      entries.set(key, String(count));
      return count;
    }),
    expire: vi.fn(async () => 1),
    del: vi.fn(async (key: string) => entries.delete(key)),
  };
  const prisma = {
    user: {
      findUnique: vi.fn(async ({ where }: { where: { phone: string } }) =>
        existing.has(where.phone) ? { id: 'user' } : null,
      ),
    },
    employee: {
      findUnique: vi.fn(async ({ where }: { where: { phone: string } }) =>
        employees.has(where.phone) ? { id: 'staff' } : null,
      ),
    },
  };
  return {
    service: new DemoRegistrationService(prisma as never, redis as never),
    entries,
    prisma,
  };
}
beforeEach(() => {
  vi.stubEnv('APP_ENV', 'local');
  vi.stubEnv('OTP_PROVIDER_MODE', 'local');
  vi.stubEnv('DEMO_REGISTRATION_ENABLED', 'true');
  vi.stubEnv(
    'OTP_LOCAL_ALLOWED_PHONES',
    '+77000000301,+77000000302,+77000000303,+77011234567',
  );
});
afterEach(() => vi.unstubAllEnvs());
describe('isolated demo registration', () => {
  it('allocates only unused synthetic numbers and never employee identities', async () => {
    const { service } = fixture(
      new Set(['+77000000301']),
      new Set(['+77000000302']),
    );
    const allocated = await service.allocate('device', '127.0.0.1');
    expect(allocated.phone).toBe('+77000000303');
    await expect(service.allocate('second', '127.0.0.1')).rejects.toThrow(
      'No unused',
    );
  });
  it('binds session to device, number, and latest challenge; rejects old or foreign challenge', async () => {
    const { service } = fixture();
    const session = await service.allocate('device', '127.0.0.1');
    const data = await service.validate(
      session.demoSessionToken,
      session.phone,
      'device',
    );
    await service.bind(session.demoSessionToken, data, 'challenge-1');
    await service.bind(session.demoSessionToken, data, 'challenge-2');
    await expect(
      service.validate(
        session.demoSessionToken,
        session.phone,
        'device',
        'challenge-1',
      ),
    ).rejects.toThrow();
    await expect(
      service.validate(session.demoSessionToken, session.phone, 'other'),
    ).rejects.toThrow();
    await expect(
      service.verifyBinding('x'.repeat(64), 'challenge-2'),
    ).rejects.toThrow();
    await expect(
      service.verifyBinding(undefined, 'challenge-2'),
    ).rejects.toThrow();
    await service.validate(
      session.demoSessionToken,
      session.phone,
      'device',
      'challenge-2',
    );
    await service.consume(session.demoSessionToken);
    await expect(
      service.validate(session.demoSessionToken, session.phone, 'device'),
    ).rejects.toThrow();
  });
  it('rejects an expired session and identities created after allocation', async () => {
    const existing = new Set<string>();
    const { service, entries } = fixture(existing);
    const allocation = await service.allocate('device', '127.0.0.1');
    existing.add(allocation.phone);
    await expect(
      service.validate(allocation.demoSessionToken, allocation.phone, 'device'),
    ).rejects.toThrow();
    existing.clear();
    const key = [...entries.keys()].find((key) =>
      key.startsWith('demo:session:'),
    )!;
    const session = JSON.parse(entries.get(key)!);
    entries.set(key, JSON.stringify({ ...session, expiresAt: Date.now() - 1 }));
    await expect(
      service.validate(allocation.demoSessionToken, allocation.phone, 'device'),
    ).rejects.toThrow();
  });
  it.each(['production', 'staging', ''])(
    'is unavailable in %s even with client knowledge of the route',
    async (environment) => {
      vi.stubEnv('APP_ENV', environment);
      const { service, prisma } = fixture();
      await expect(service.allocate('device', '127.0.0.1')).rejects.toThrow(
        'unavailable',
      );
      expect(prisma.user.findUnique).not.toHaveBeenCalled();
    },
  );
});
