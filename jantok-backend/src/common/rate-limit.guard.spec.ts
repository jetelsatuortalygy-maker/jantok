import { describe, expect, it, vi } from 'vitest';
import { RateLimitGuard } from './rate-limit.guard.js';

const context = (path = '/api/v1/menu') =>
  ({
    getType: () => 'http',
    switchToHttp: () => ({ getRequest: () => ({ ip: '1.2.3.4', path }) }),
  }) as never;

describe('RateLimitGuard', () => {
  it('allows requests under the limit and rejects above it', async () => {
    process.env.API_RATE_LIMIT_PER_MINUTE = '2';
    let count = 0;
    const redis = { incr: vi.fn(async () => ++count), expire: vi.fn() };
    const guard = new RateLimitGuard(redis as never);
    await expect(guard.canActivate(context())).resolves.toBe(true);
    await expect(guard.canActivate(context())).resolves.toBe(true);
    await expect(guard.canActivate(context())).rejects.toMatchObject({
      response: { code: 'RATE_LIMITED' },
    });
    delete process.env.API_RATE_LIMIT_PER_MINUTE;
  });

  it('stays open when Redis fails', async () => {
    const redis = { incr: vi.fn().mockRejectedValue(new Error('down')) };
    const guard = new RateLimitGuard(redis as never);
    await expect(guard.canActivate(context())).resolves.toBe(true);
  });

  it('skips the liveness probe', async () => {
    const redis = { incr: vi.fn() };
    const guard = new RateLimitGuard(redis as never);
    await expect(
      guard.canActivate(context('/api/v1/health/live')),
    ).resolves.toBe(true);
    expect(redis.incr).not.toHaveBeenCalled();
  });
});
