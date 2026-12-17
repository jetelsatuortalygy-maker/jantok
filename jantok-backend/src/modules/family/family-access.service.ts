import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { CoAdultStatus, SubscriptionStatus } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service.js';
import { AuditService } from '../audit/audit.service.js';
import { normalizeCustomerPhone } from '../../common/phone.js';

export const MAX_CO_ADULTS = 1;
const OPEN = [CoAdultStatus.INVITED, CoAdultStatus.ACTIVE];

/**
 * Second adult in a family. A co-adult acts on the owner's household only for
 * the shared scope: reading the family, the menu, swapping meals, following
 * deliveries. Every other endpoint keeps using the caller's own household.
 */
@Injectable()
export class FamilyAccessService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  /** Active shared household for a co-adult, or null. */
  async sharedAccess(userId: string) {
    return this.prisma.householdCoAdult.findFirst({
      where: {
        userId,
        status: CoAdultStatus.ACTIVE,
        household: { deletedAt: null, owner: { status: 'ACTIVE' } },
      },
      select: {
        id: true,
        householdId: true,
        household: { select: { ownerUserId: true } },
      },
    });
  }

  /**
   * The user whose household the shared-scope endpoints should act on: the
   * owner of the family the caller was invited to, otherwise the caller.
   */
  async familyOwnerId(userId: string) {
    const access = await this.sharedAccess(userId);
    return access?.household.ownerUserId ?? userId;
  }

  async role(userId: string) {
    return (await this.sharedAccess(userId)) ? 'CO_ADULT' : 'OWNER';
  }

  private async ownHousehold(userId: string) {
    const household = await this.prisma.household.findFirst({
      where: { ownerUserId: userId, deletedAt: null },
      select: { id: true },
    });
    if (!household)
      throw new NotFoundException({
        code: 'HOUSEHOLD_NOT_FOUND',
        message: 'Household not found',
      });
    return household;
  }

  async list(ownerUserId: string) {
    const household = await this.ownHousehold(ownerUserId);
    return this.prisma.householdCoAdult.findMany({
      where: { householdId: household.id, status: { in: OPEN } },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        phone: true,
        status: true,
        createdAt: true,
        acceptedAt: true,
        user: { select: { firstName: true } },
      },
    });
  }

  async invite(ownerUserId: string, rawPhone: string, requestId: string) {
    if (await this.sharedAccess(ownerUserId))
      throw new ForbiddenException({
        code: 'CO_ADULT_CANNOT_INVITE',
        message: 'Only the family owner can invite another adult',
      });
    const phone = normalizeCustomerPhone(rawPhone);
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerUserId },
      select: { phone: true },
    });
    if (owner.phone === phone)
      throw new UnprocessableEntityException({
        code: 'CO_ADULT_SELF_INVITE',
        message: 'You cannot invite yourself',
      });
    const household = await this.ownHousehold(ownerUserId);
    return this.prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`co-adults:${household.id}`}))`;
      const open = await tx.householdCoAdult.findMany({
        where: { householdId: household.id, status: { in: OPEN } },
      });
      const existing = open.find((item) => item.phone === phone);
      if (existing) return existing;
      if (open.length >= MAX_CO_ADULTS)
        throw new ConflictException({
          code: 'CO_ADULT_LIMIT_REACHED',
          message: 'Only one more adult can be added to a family',
        });
      const created = await tx.householdCoAdult.create({
        data: {
          householdId: household.id,
          phone,
          invitedByUserId: ownerUserId,
        },
      });
      await this.audit.record(
        {
          actorUserId: ownerUserId,
          action: 'CO_ADULT_INVITED',
          entityType: 'HouseholdCoAdult',
          entityId: created.id,
          requestId,
        },
        tx,
      );
      return created;
    });
  }

  async revoke(ownerUserId: string, id: string, requestId: string) {
    const household = await this.ownHousehold(ownerUserId);
    const changed = await this.prisma.householdCoAdult.updateMany({
      where: { id, householdId: household.id, status: { in: OPEN } },
      data: { status: CoAdultStatus.REVOKED, revokedAt: new Date() },
    });
    if (!changed.count)
      throw new NotFoundException({
        code: 'CO_ADULT_NOT_FOUND',
        message: 'Invitation not found',
      });
    await this.audit.record({
      actorUserId: ownerUserId,
      action: 'CO_ADULT_REVOKED',
      entityType: 'HouseholdCoAdult',
      entityId: id,
      requestId,
    });
    return { revoked: true };
  }

  /** Invitations addressed to the caller's verified phone. */
  async invitations(userId: string) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      select: { phone: true },
    });
    return this.prisma.householdCoAdult.findMany({
      where: {
        phone: user.phone,
        status: CoAdultStatus.INVITED,
        household: { deletedAt: null, ownerUserId: { not: userId } },
      },
      select: {
        id: true,
        createdAt: true,
        invitedBy: { select: { firstName: true } },
        household: { select: { name: true } },
      },
    });
  }

  async accept(userId: string, id: string, requestId: string) {
    return this.prisma.$transaction(async (tx) => {
      const user = await tx.user.findUniqueOrThrow({
        where: { id: userId },
        select: { phone: true, status: true },
      });
      const invitation = await tx.householdCoAdult.findFirst({
        where: {
          id,
          phone: user.phone,
          status: CoAdultStatus.INVITED,
          household: { deletedAt: null, ownerUserId: { not: userId } },
        },
      });
      if (!invitation || user.status !== 'ACTIVE')
        throw new NotFoundException({
          code: 'CO_ADULT_NOT_FOUND',
          message: 'Invitation not found',
        });
      const activeOwn = await tx.subscription.count({
        where: {
          household: { ownerUserId: userId },
          status: {
            in: [
              SubscriptionStatus.ACTIVE,
              SubscriptionStatus.PAUSED,
              SubscriptionStatus.PENDING_PAYMENT,
            ],
          },
        },
      });
      if (activeOwn)
        throw new ConflictException({
          code: 'ACTIVE_SUBSCRIPTION_EXISTS',
          message: 'Finish your own subscription before joining a family',
        });
      await tx.householdCoAdult.updateMany({
        where: { userId, status: CoAdultStatus.ACTIVE },
        data: { status: CoAdultStatus.REVOKED, revokedAt: new Date() },
      });
      const changed = await tx.householdCoAdult.updateMany({
        where: { id, status: CoAdultStatus.INVITED },
        data: {
          status: CoAdultStatus.ACTIVE,
          userId,
          acceptedAt: new Date(),
        },
      });
      if (!changed.count)
        throw new ConflictException({
          code: 'CO_ADULT_ALREADY_HANDLED',
          message: 'Invitation was already handled',
        });
      await this.audit.record(
        {
          actorUserId: userId,
          action: 'CO_ADULT_ACCEPTED',
          entityType: 'HouseholdCoAdult',
          entityId: id,
          requestId,
        },
        tx,
      );
      return { accepted: true, householdId: invitation.householdId };
    });
  }

  async leave(userId: string, requestId: string) {
    const changed = await this.prisma.householdCoAdult.updateMany({
      where: { userId, status: CoAdultStatus.ACTIVE },
      data: { status: CoAdultStatus.REVOKED, revokedAt: new Date() },
    });
    if (changed.count)
      await this.audit.record({
        actorUserId: userId,
        action: 'CO_ADULT_LEFT',
        entityType: 'User',
        entityId: userId,
        requestId,
      });
    return { left: changed.count > 0 };
  }
}
