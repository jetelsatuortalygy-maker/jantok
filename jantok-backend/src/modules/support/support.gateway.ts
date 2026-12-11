import { jwtVerify } from 'jose';
import type { OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  SubscribeMessage,
  WebSocketGateway,
  WsException,
} from '@nestjs/websockets';
import { plainToInstance } from 'class-transformer';
import { IsUUID, validate } from 'class-validator';
import type { Socket } from 'socket.io';
import { PrismaService } from '../../database/prisma.service.js';
import { SupportService } from './support.service.js';
import { SendSupportMessageDto } from './support.dto.js';

class SocketMessageDto extends SendSupportMessageDto {
  @IsUUID() threadId!: string;
}
type AuthenticatedSocket = Socket & {
  data: {
    auth?: {
      userId: string;
      sessionId: string;
      accessExpiresAt: number;
      employeeId?: string;
    };
  };
};

@WebSocketGateway({
  namespace: '/support',
  maxHttpBufferSize: 65536,
  cors: {
    origin: (process.env.CORS_ORIGINS ?? 'http://localhost:3000').split(','),
    credentials: true,
  },
})
export class SupportGateway
  implements
    OnGatewayConnection,
    OnGatewayDisconnect,
    OnModuleInit,
    OnModuleDestroy
{
  private readonly clients = new Set<AuthenticatedSocket>();
  private readonly requestRates = new Map<
    string,
    { count: number; expiresAt: number }
  >();
  private sweep?: ReturnType<typeof setInterval>;
  constructor(
    private readonly prisma: PrismaService,
    private readonly support: SupportService,
  ) {}
  onModuleInit() {
    this.sweep = setInterval(() => {
      for (const [key, value] of this.requestRates)
        if (value.expiresAt <= Date.now()) this.requestRates.delete(key);
      void Promise.all(
        [...this.clients].map(async (client) => {
          try {
            await this.authorize(client);
          } catch {
            client.disconnect(true);
            this.clients.delete(client);
          }
        }),
      );
    }, 5000);
    this.sweep.unref();
  }
  onModuleDestroy() {
    if (this.sweep) clearInterval(this.sweep);
    for (const client of this.clients) client.disconnect(true);
    this.clients.clear();
    this.requestRates.clear();
  }
  handleDisconnect(client: AuthenticatedSocket) {
    this.clients.delete(client);
  }
  async handleConnection(client: AuthenticatedSocket) {
    const header = client.handshake.headers.authorization;
    const token =
      typeof client.handshake.auth?.token === 'string'
        ? client.handshake.auth.token
        : header?.match(/^Bearer (.+)$/)?.[1];
    if (!token) return client.disconnect(true);
    try {
      const { payload } = await jwtVerify(
        token,
        new TextEncoder().encode(process.env.JWT_ACCESS_SECRET),
        { algorithms: ['HS256'] },
      );
      if (
        typeof payload.sub !== 'string' ||
        typeof payload.sid !== 'string' ||
        typeof payload.exp !== 'number'
      )
        throw new Error('Invalid claims');
      client.data.auth = {
        userId: payload.sub,
        sessionId: payload.sid,
        accessExpiresAt: payload.exp * 1000,
      };
      await this.authorize(client);
      this.clients.add(client);
    } catch {
      client.disconnect(true);
    }
  }
  private async authorize(client: AuthenticatedSocket, threadId?: string) {
    const auth = client.data.auth;
    if (!auth || auth.accessExpiresAt <= Date.now())
      throw new WsException('Session expired');
    const session = await this.prisma.userSession.findFirst({
      where: {
        id: auth.sessionId,
        userId: auth.userId,
        revokedAt: null,
        expiresAt: { gt: new Date() },
        user: { status: 'ACTIVE' },
      },
      select: { id: true, authMethod: true },
    });
    if (!session) throw new WsException('Session revoked');
    const employee = await this.prisma.employee.findUnique({
      where: { userId: auth.userId },
      select: { id: true },
    });
    if (employee) {
      if (session.authMethod !== 'PASSWORD_OTP')
        throw new WsException('Staff MFA required');
      const permitted = await this.support.assertStaffPermission(auth.userId);
      auth.employeeId = permitted.id;
    } else {
      delete auth.employeeId;
      if (threadId)
        await this.support.assertCustomerThread(auth.userId, threadId);
    }
    return auth;
  }
  private limit(client: AuthenticatedSocket) {
    const now = Date.now();
    const key = client.data.auth?.userId;
    if (!key) throw new WsException('Authentication required');
    let rate = this.requestRates.get(key);
    if (!rate || rate.expiresAt <= now) {
      rate = { count: 0, expiresAt: now + 60000 };
      this.requestRates.set(key, rate);
    }
    if (++rate.count > 60) throw new WsException('Too many support requests');
  }
  @SubscribeMessage('thread:join')
  async join(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() data: { threadId?: string },
  ) {
    this.limit(client);
    if (
      typeof data?.threadId !== 'string' ||
      !/^[0-9a-f-]{36}$/i.test(data.threadId)
    )
      throw new WsException('Invalid thread');
    try {
      await this.authorize(client, data.threadId);
    } catch {
      throw new WsException('Thread access denied');
    }
    await client.join(`thread:${data.threadId}`);
    return { joined: data.threadId };
  }
  @SubscribeMessage('message:send')
  async send(
    @ConnectedSocket() client: AuthenticatedSocket,
    @MessageBody() raw: unknown,
  ) {
    this.limit(client);
    if (!raw || typeof raw !== 'object' || Array.isArray(raw))
      throw new WsException('Invalid support message');
    const data = plainToInstance(SocketMessageDto, raw);
    if (
      (await validate(data, { whitelist: true, forbidNonWhitelisted: true }))
        .length ||
      !data.body.trim()
    )
      throw new WsException('Invalid support message');
    let auth;
    try {
      auth = await this.authorize(client, data.threadId);
    } catch {
      throw new WsException('Thread access denied');
    }
    const message = auth.employeeId
      ? await this.support.sendStaff(auth.employeeId, data.threadId, data)
      : await this.support.sendCustomer(auth.userId, data.threadId, data);
    await this.publish(data.threadId, message);
    return message;
  }
  async publish(threadId: string, message: unknown) {
    await Promise.all(
      [...this.clients]
        .filter((client) => client.rooms.has(`thread:${threadId}`))
        .map(async (client) => {
          try {
            await this.authorize(client, threadId);
            client.emit('message:created', message);
          } catch {
            await client.leave(`thread:${threadId}`);
            client.disconnect(true);
            this.clients.delete(client);
          }
        }),
    );
  }
}
