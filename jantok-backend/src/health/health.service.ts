import { Injectable, ServiceUnavailableException } from '@nestjs/common';
import { HeadBucketCommand, S3Client } from '@aws-sdk/client-s3';
import { Redis } from 'ioredis';
import { PrismaService } from '../database/prisma.service.js';

type ReadinessResult = {
  status: string;
  checks: Record<string, string>;
  timestamp: string;
};

@Injectable()
export class HealthService {
  private cached?: { expiresAt: number; result: Promise<ReadinessResult> };

  constructor(private readonly prisma: PrismaService) {}

  /**
   * The probe is public, so concurrent and repeated calls share one
   * dependency check for a few seconds instead of opening new Redis and S3
   * connections on every request.
   */
  checkReadiness(): Promise<ReadinessResult> {
    const now = Date.now();
    if (this.cached && this.cached.expiresAt > now) return this.cached.result;
    const ttl = Number(process.env.READINESS_CACHE_MS ?? 5_000);
    const result = this.probe();
    this.cached = { expiresAt: now + ttl, result };
    return result;
  }

  private async probe(): Promise<ReadinessResult> {
    const redisUrl = process.env.REDIS_URL;
    const s3Endpoint = process.env.S3_ENDPOINT;
    const s3Bucket = process.env.S3_BUCKET;
    const s3AccessKeyId = process.env.S3_ACCESS_KEY_ID;
    const s3SecretAccessKey = process.env.S3_SECRET_ACCESS_KEY;
    if (
      !redisUrl ||
      !s3Endpoint ||
      !s3Bucket ||
      !s3AccessKeyId ||
      !s3SecretAccessKey
    ) {
      throw new ServiceUnavailableException(
        'Dependency configuration is missing',
      );
    }
    const redis = new Redis(redisUrl, {
      lazyConnect: true,
      connectTimeout: 2_000,
      commandTimeout: 2_000,
      maxRetriesPerRequest: 0,
      enableOfflineQueue: false,
    });
    const storage = new S3Client({
      endpoint: s3Endpoint,
      region: process.env.S3_REGION ?? 'us-east-1',
      forcePathStyle: true,
      credentials: {
        accessKeyId: s3AccessKeyId,
        secretAccessKey: s3SecretAccessKey,
      },
    });

    try {
      await Promise.all([
        this.prisma.$queryRaw`SELECT 1`,
        redis.connect(),
        storage.send(new HeadBucketCommand({ Bucket: s3Bucket })),
      ]);
      await redis.ping();
      return {
        status: 'ok',
        checks: { postgres: 'up', redis: 'up', storage: 'up' },
        timestamp: new Date().toISOString(),
      };
    } catch {
      throw new ServiceUnavailableException(
        'A required dependency is unavailable',
      );
    } finally {
      redis.disconnect();
      storage.destroy();
    }
  }
}
