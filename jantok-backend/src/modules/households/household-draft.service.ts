import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createCipheriv, createDecipheriv, randomBytes } from 'node:crypto';
import { PrismaService } from '../../database/prisma.service.js';
import type { SaveOnboardingDraftDto } from './household.dto.js';

function payloadJson(payload: Record<string, unknown>) {
  const json = JSON.stringify(payload);
  if (Buffer.byteLength(json, 'utf8') > 65536)
    throw new BadRequestException('Onboarding draft is too large');
  const visit = (value: unknown, depth: number) => {
    if (depth > 12)
      throw new BadRequestException('Onboarding draft is too deeply nested');
    if (value && typeof value === 'object')
      for (const [key, item] of Object.entries(value)) {
        if (
          [
            'proto',
            'prototype',
            'constructor',
            'password',
            'passwordhash',
            'confirmpassword',
            'accesstoken',
            'refreshtoken',
            'demosessiontoken',
            'otpcode',
          ].includes(key.replace(/[_-]/g, '').toLowerCase())
        )
          throw new BadRequestException('Unsupported draft field');
        visit(item, depth + 1);
      }
  };
  visit(payload, 0);
  return json;
}

@Injectable()
export class HouseholdDraftService {
  constructor(private readonly prisma: PrismaService) {}
  private async ownedHousehold(userId: string) {
    const value = await this.prisma.household.findFirst({
      where: { ownerUserId: userId, deletedAt: null },
      select: { id: true },
    });
    if (!value) throw new NotFoundException('Household not found');
    return value;
  }
  private encrypt(id: string, version: number, json: string) {
    const iv = randomBytes(12);
    const cipher = createCipheriv(
      'aes-256-gcm',
      Buffer.from(process.env.PII_ENCRYPTION_KEY!, 'hex'),
      iv,
    );
    cipher.setAAD(Buffer.from(`onboarding:${id}:${version}`));
    const encrypted = Buffer.concat([
      cipher.update(json, 'utf8'),
      cipher.final(),
    ]);
    return Buffer.concat([iv, cipher.getAuthTag(), encrypted]).toString(
      'base64',
    );
  }
  private present(row: {
    householdId: string;
    version: number;
    step: string;
    currentMemberId: string | null;
    encryptedPayload: string;
    updatedAt: Date;
  }) {
    const raw = Buffer.from(row.encryptedPayload, 'base64');
    const cipher = createDecipheriv(
      'aes-256-gcm',
      Buffer.from(process.env.PII_ENCRYPTION_KEY!, 'hex'),
      raw.subarray(0, 12),
    );
    cipher.setAAD(Buffer.from(`onboarding:${row.householdId}:${row.version}`));
    cipher.setAuthTag(raw.subarray(12, 28));
    const json = Buffer.concat([
      cipher.update(raw.subarray(28)),
      cipher.final(),
    ]).toString('utf8');
    return {
      version: row.version,
      step: row.step,
      currentMemberId: row.currentMemberId,
      payload: JSON.parse(json) as Record<string, unknown>,
      updatedAt: row.updatedAt,
    };
  }
  async get(userId: string) {
    const household = await this.ownedHousehold(userId);
    const row = await this.prisma.householdOnboardingDraft.findUnique({
      where: { householdId: household.id },
    });
    return row
      ? this.present(row)
      : {
          version: 0,
          step: 'FAMILY',
          currentMemberId: null,
          payload: {},
          updatedAt: null,
        };
  }
  async save(userId: string, dto: SaveOnboardingDraftDto) {
    const household = await this.ownedHousehold(userId);
    const json = payloadJson(dto.payload);
    return this.prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`draft:${household.id}`}))`;
      if (
        dto.currentMemberId &&
        !(await tx.householdMember.findFirst({
          where: {
            id: dto.currentMemberId,
            householdId: household.id,
            deletedAt: null,
          },
          select: { id: true },
        }))
      )
        throw new NotFoundException('Member not found');
      const current = await tx.householdOnboardingDraft.findUnique({
        where: { householdId: household.id },
      });
      if ((current?.version ?? 0) !== dto.expectedVersion)
        throw new ConflictException({
          code: 'DRAFT_VERSION_CONFLICT',
          message: 'A newer onboarding draft exists',
          details: { version: current?.version ?? 0 },
        });
      const version = dto.expectedVersion + 1;
      const data = {
        version,
        step: dto.step,
        currentMemberId: dto.currentMemberId ?? null,
        encryptedPayload: this.encrypt(household.id, version, json),
      };
      const row = await tx.householdOnboardingDraft.upsert({
        where: { householdId: household.id },
        create: { householdId: household.id, ...data },
        update: data,
      });
      return this.present(row);
    });
  }
  async remove(userId: string, version: number) {
    const household = await this.ownedHousehold(userId);
    return this.prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`draft:${household.id}`}))`;
      const row = await tx.householdOnboardingDraft.findUnique({
        where: { householdId: household.id },
      });
      if ((row?.version ?? 0) !== version)
        throw new ConflictException('A newer onboarding draft exists');
      if (row)
        await tx.householdOnboardingDraft.delete({
          where: { householdId: household.id },
        });
      return { deleted: true };
    });
  }
}
