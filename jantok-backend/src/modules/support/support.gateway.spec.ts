import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { SignJWT } from 'jose';
import { SupportGateway } from './support.gateway.js';
const threadId = '10000000-0000-4000-8000-000000000001';
async function fixture(staff = true) {
  const session = {
    value: {
      id: 'session',
      authMethod: staff ? 'PASSWORD_OTP' : 'PASSWORD',
    } as { id: string; authMethod: string } | null,
  };
  const prisma = {
    userSession: { findFirst: vi.fn(async () => session.value) },
    employee: {
      findUnique: vi.fn(async () => (staff ? { id: 'employee' } : null)),
    },
  };
  const support = {
    assertStaffPermission: vi.fn(async () => ({ id: 'employee' })),
    assertCustomerThread: vi.fn(async () => ({ id: threadId })),
    sendStaff: vi.fn(async () => ({ id: 'message' })),
    sendCustomer: vi.fn(async () => ({ id: 'message' })),
  };
  const token = await new SignJWT({ sid: 'session' })
    .setSubject('user')
    .setProtectedHeader({ alg: 'HS256' })
    .setExpirationTime('5m')
    .sign(new TextEncoder().encode(process.env.JWT_ACCESS_SECRET));
  const rooms = new Set<string>();
  const client = {
    handshake: { headers: {}, auth: { token } },
    data: {},
    rooms,
    emit: vi.fn(),
    disconnect: vi.fn(),
    join: vi.fn(async (room: string) => {
      rooms.add(room);
    }),
    leave: vi.fn(async (room: string) => {
      rooms.delete(room);
    }),
  };
  const gateway = new SupportGateway(prisma as never, support as never);
  await gateway.handleConnection(client as never);
  return { gateway, client, session, support };
}
beforeEach(() => vi.stubEnv('JWT_ACCESS_SECRET', 'x'.repeat(32)));
afterEach(() => vi.unstubAllEnvs());
describe('support websocket authorization', () => {
  it('checks staff MFA on send even without joining a room', async () => {
    const { gateway, client, session, support } = await fixture();
    session.value!.authMethod = 'PASSWORD';
    await expect(
      gateway.send(client as never, {
        threadId,
        body: 'Hello',
        clientMessageId: 'message-123',
      }),
    ).rejects.toThrow('Thread access denied');
    expect(support.sendStaff).not.toHaveBeenCalled();
  });
  it('checks current permissions on each send', async () => {
    const { gateway, client, support } = await fixture();
    support.assertStaffPermission.mockRejectedValueOnce(new Error('denied'));
    await expect(
      gateway.send(client as never, {
        threadId,
        body: 'Hello',
        clientMessageId: 'message-123',
      }),
    ).rejects.toThrow('Thread access denied');
    expect(support.sendStaff).not.toHaveBeenCalled();
  });
  it('does not broadcast to a previously authorized room after session revocation', async () => {
    const { gateway, client, session } = await fixture();
    await gateway.join(client as never, { threadId });
    session.value = null;
    await gateway.publish(threadId, { id: 'private-new-message' });
    expect(client.emit).not.toHaveBeenCalled();
    expect(client.disconnect).toHaveBeenCalledWith(true);
    expect(client.rooms.size).toBe(0);
  });
  it('checks ownership for customer sends and validates fields', async () => {
    const { gateway, client, support } = await fixture(false);
    support.assertCustomerThread.mockRejectedValueOnce(new Error('not owned'));
    await expect(
      gateway.send(client as never, {
        threadId,
        body: 'Hello',
        clientMessageId: 'message-123',
      }),
    ).rejects.toThrow('Thread access denied');
    await expect(
      gateway.send(client as never, {
        threadId,
        body: 'x'.repeat(4001),
        clientMessageId: 'message-123',
      }),
    ).rejects.toThrow('Invalid support message');
    expect(support.sendCustomer).not.toHaveBeenCalled();
  });
});
