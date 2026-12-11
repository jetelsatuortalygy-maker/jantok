import {
  BadRequestException,
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { createHash, randomBytes } from 'node:crypto';
import type { Redis } from 'ioredis';
import { PrismaService } from '../../database/prisma.service.js';
import { REDIS } from '../../redis/redis.module.js';

type DemoSession = {
  phone: string;
  deviceId: string;
  expiresAt: number;
  challengeId?: string;
};

@Injectable()
export class DemoRegistrationService {
  constructor(
    private readonly prisma: PrismaService,
    @Inject(REDIS) private readonly redis: Redis,
  ) {}

  enabled() {
    return (
      ['local', 'test'].includes(process.env.APP_ENV ?? '') &&
      process.env.OTP_PROVIDER_MODE === 'local' &&
      process.env.DEMO_REGISTRATION_ENABLED === 'true'
    );
  }
  private gate() {
    if (!this.enabled())
      throw new NotFoundException('Demo registration is unavailable');
  }
  private hash(value: string) {
    return createHash('sha256').update(value).digest('hex');
  }
  private async unused(phone: string) {
    const [user, employee] = await Promise.all([
      this.prisma.user.findUnique({ where: { phone }, select: { id: true } }),
      this.prisma.employee.findUnique({
        where: { phone },
        select: { id: true },
      }),
    ]);
    return !user && !employee;
  }
  async allocate(deviceId: string, ip: string) {
    this.gate();
    for (const [scope, value, maximum] of [
      ['device', deviceId, 8],
      ['ip', ip, 40],
    ] as const) {
      const key = `demo:allocation:${scope}:${this.hash(value)}`;
      const count = await this.redis.incr(key);
      if (count === 1) await this.redis.expire(key, 3600);
      if (count > maximum)
        throw new HttpException(
          'Too many demo registrations',
          HttpStatus.TOO_MANY_REQUESTS,
        );
    }
    const phones = (process.env.OTP_LOCAL_ALLOWED_PHONES ?? '')
      .split(',')
      .map((value) => value.trim())
      .filter((phone) => /^\+7700000\d{4}$/.test(phone));
    for (const phone of phones) {
      if (!(await this.unused(phone))) continue;
      const token = randomBytes(32).toString('hex');
      const reserved = await this.redis.set(
        `demo:reserved:${phone}`,
        this.hash(token),
        'EX',
        1800,
        'NX',
      );
      if (!reserved) continue;
      const value: DemoSession = {
        phone,
        deviceId,
        expiresAt: Date.now() + 1800_000,
      };
      await this.redis.set(
        `demo:session:${this.hash(token)}`,
        JSON.stringify(value),
        'EX',
        1800,
      );
      return { phone, demoSessionToken: token, expiresInSeconds: 1800 };
    }
    throw new BadRequestException({
      code: 'DEMO_NUMBERS_EXHAUSTED',
      message: 'No unused demonstration numbers are available',
    });
  }
  async validate(
    token: string,
    phone: string,
    deviceId: string,
    challengeId?: string,
  ) {
    this.gate();
    const raw = await this.redis.get(`demo:session:${this.hash(token)}`);
    const session = raw ? (JSON.parse(raw) as DemoSession) : null;
    if (
      !session ||
      session.expiresAt <= Date.now() ||
      session.phone !== phone ||
      session.deviceId !== deviceId ||
      (challengeId && session.challengeId !== challengeId) ||
      !(await this.unused(phone))
    ) {
      throw new UnauthorizedException({
        code: 'DEMO_SESSION_INVALID',
        message: 'Demo registration session is invalid or expired',
      });
    }
    return session;
  }
  async bind(token: string, session: DemoSession, challengeId: string) {
    const ttl = Math.max(1, Math.ceil((session.expiresAt - Date.now()) / 1000));
    await this.redis.set(
      `demo:session:${this.hash(token)}`,
      JSON.stringify({ ...session, challengeId }),
      'EX',
      ttl,
    );
    await this.redis.set(
      `demo:challenge:${challengeId}`,
      this.hash(token),
      'EX',
      ttl,
    );
  }
  async verifyBinding(token: string | undefined, challengeId: string) {
    const bound = await this.redis.get(`demo:challenge:${challengeId}`);
    if (bound && (!token || this.hash(token) !== bound))
      throw new UnauthorizedException(
        'Demo challenge belongs to another session',
      );
  }
  async consume(token: string) {
    await this.redis.del(`demo:session:${this.hash(token)}`);
  }
}
