import { ConflictException, Injectable, Logger } from '@nestjs/common';
import { randomInt } from 'node:crypto';
import { deletePhoto } from '../../common/photo-storage.js';
import { PrismaService } from '../../database/prisma.service.js';
import { AuditService } from '../audit/audit.service.js';
import type { AuthContext } from '../../common/auth-context.js';

const OPEN_SUBSCRIPTION_STATUSES = [
  'PENDING_PAYMENT',
  'ACTIVE',
  'PAUSED',
] as const;

/**
 * Account deletion requested by the customer (App Store / Google Play rule).
 * Personal data is erased or anonymized; payment, order and receipt records
 * stay for accounting, linked only to the anonymized account.
 */
@Injectable()
export class AccountService {
  private readonly logger = new Logger(AccountService.name);
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  async deleteAccount(auth: AuthContext, requestId: string) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: auth.userId },
      include: { household: true, employee: { select: { id: true } } },
    });
    if (user.employee)
      throw new ConflictException({
        code: 'STAFF_ACCOUNT_DELETION_FORBIDDEN',
        message: 'Staff accounts are removed by an administrator',
      });
    if (user.household) {
      const open = await this.prisma.subscription.count({
        where: {
          householdId: user.household.id,
          status: { in: [...OPEN_SUBSCRIPTION_STATUSES] },
        },
      });
      if (open)
        throw new ConflictException({
          code: 'ACTIVE_SUBSCRIPTION_EXISTS',
          message:
            'Cancel the active subscription or contact support before deleting the account',
        });
    }
    const now = new Date();
    const householdId = user.household?.id;
    await this.prisma.$transaction(async (tx) => {
      await tx.userSession.updateMany({
        where: { userId: user.id, revokedAt: null },
        data: { revokedAt: now, revocationReason: 'ACCOUNT_DELETED' },
      });
      await tx.deviceToken.updateMany({
        where: { userId: user.id, revokedAt: null },
        data: { revokedAt: now },
      });
      await tx.notificationPreference.deleteMany({
        where: { userId: user.id },
      });
      // Close family sharing both ways: invitations sent and access received.
      await tx.householdCoAdult.updateMany({
        where: {
          status: { not: 'REVOKED' },
          OR: [
            { userId: user.id },
            { phone: user.phone },
            ...(householdId ? [{ householdId }] : []),
          ],
        },
        data: { status: 'REVOKED', revokedAt: now },
      });
      if (householdId) {
        const members = await tx.householdMember.findMany({
          where: { householdId },
          select: { id: true },
        });
        const memberIds = members.map((member) => member.id);
        await tx.memberAllergy.deleteMany({
          where: { memberId: { in: memberIds } },
        });
        await tx.memberFoodPreference.deleteMany({
          where: { memberId: { in: memberIds } },
        });
        await tx.memberSport.deleteMany({
          where: { memberId: { in: memberIds } },
        });
        await tx.memberProfile.updateMany({
          where: { memberId: { in: memberIds } },
          data: {
            heightCm: null,
            weightKg: null,
            sportNotes: null,
            notes: null,
          },
        });
        await tx.memberQuestionnaireRevision.updateMany({
          where: { memberId: { in: memberIds } },
          data: { encryptedPayload: '' },
        });
        await tx.householdMember.updateMany({
          where: { householdId },
          data: { firstName: 'Удалено', birthDate: null, deletedAt: now },
        });
        await tx.householdAddress.updateMany({
          where: { householdId },
          data: {
            streetAddress: 'Удалено',
            apartment: null,
            entrance: null,
            floor: null,
            intercom: null,
            deliveryInstructions: null,
            landmarks: null,
            latitude: null,
            longitude: null,
            isDefault: false,
            deletedAt: now,
          },
        });
        await tx.paymentMethod.updateMany({
          where: { householdId, revokedAt: null },
          data: { active: false, mandateActive: false, revokedAt: now },
        });
        await tx.householdOnboardingDraft.deleteMany({
          where: { householdId },
        });
        await tx.household.update({
          where: { id: householdId },
          data: { name: null, deletedAt: now },
        });
      }
      await tx.user.update({
        where: { id: user.id },
        data: {
          // +999 is an unassigned country code: E.164-shaped, never a real phone.
          phone: `+999${randomInt(10 ** 11, 10 ** 12)}`,
          firstName: 'Удалённый',
          lastName: 'пользователь',
          passwordHash: null,
          referralCode: null,
          avatarKey: null,
          status: 'DELETED',
          deletedAt: now,
        },
      });
      await this.audit.record(
        {
          actorUserId: user.id,
          action: 'ACCOUNT_DELETED',
          entityType: 'User',
          entityId: user.id,
          reason: 'Customer request',
          requestId,
        },
        tx,
      );
    });
    if (user.avatarKey)
      await deletePhoto(user.avatarKey).catch((error: Error) =>
        this.logger.warn(`Profile photo was not deleted: ${error.message}`),
      );
    return { deleted: true };
  }
}
