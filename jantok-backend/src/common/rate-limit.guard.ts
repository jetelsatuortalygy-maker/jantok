import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  Logger,
} from '@nestjs/common';
import type { Redis } from 'ioredis';
import { REDIS } from '../redis/redis.module.js';

type RateLimitedRequest = {
  ip?: string;
  method?: string;
  path?: string;
  socket?: { remoteAddress?: string };
};

/**
 * Global fixed-window limit per client IP. Endpoint-specific limits (OTP,
 * password login) still apply on top of this one. When Redis is unavailable
 * the request is allowed, so a cache outage does not take the API down.
 */
@Injectable()
export class RateLimitGuard implements CanActivate {
  private readonly logger = new Logger(RateLimitGuard.name);
  constructor(@Inject(REDIS) private readonly redis: Redis) {}

  async canActivate(context: ExecutionContext) {
    if (context.getType() !== 'http') return true;
    const request = context.switchToHttp().getRequest<RateLimitedRequest>();
    if (request.path?.endsWith('/health/live')) return true;
    const limit = Number(process.env.API_RATE_LIMIT_PER_MINUTE ?? 300);
    if (!Number.isFinite(limit) || limit <= 0) return true;
    const ip = request.ip ?? request.socket?.remoteAddress ?? 'unknown';
    const window = Math.floor(Date.now() / 60_000);
    const key = `api:rate:${ip}:${window}`;
    let count: number;
    try {
      count = await this.redis.incr(key);
      if (count === 1) await this.redis.expire(key, 61);
    } catch (error) {
      this.logger.warn(`Rate limit skipped: ${(error as Error).message}`);
      return true;
    }
    if (count > limit)
      throw new HttpException(
        {
          code: 'RATE_LIMITED',
          message: 'Too many requests',
          details: {
            retryAfterSeconds: 60 - (Math.floor(Date.now() / 1000) % 60),
          },
        },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    return true;
  }
}
