import { describe, expect, it, vi } from 'vitest';
import { PermissionsGuard } from './permissions.guard.js';

function context() {
  return {
    getHandler: () => null,
    getClass: () => null,
    switchToHttp: () => ({
      getRequest: () => ({
        auth: { userId: 'staff-1', sessionId: 'session-1' },
      }),
    }),
  };
}

describe('staff session assurance', () => {
  it.each(['PASSWORD', 'OTP'])('rejects a %s session', async (authMethod) => {
    const employee = vi.fn();
    const prisma = {
      userSession: {
        findUnique: vi.fn().mockResolvedValue({ authMethod }),
      },
      employee: { findFirst: employee },
    };
    const reflector = { getAllAndOverride: () => 'staff.access' };
    const guard = new PermissionsGuard(reflector as never, prisma as never);
    await expect(guard.canActivate(context() as never)).rejects.toThrow(
      'Staff access requires password and OTP in the same session',
    );
    expect(employee).not.toHaveBeenCalled();
  });
});
