import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { Prisma } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service.js';
import { subscriptionSummary } from '../subscriptions/calendar-policy.js';

const RESOURCE_PERMISSION: Record<string, string> = {
  customers: 'users.view',
  households: 'users.view',
  members: 'users.view',
  tasks: 'support.manage',
  subscriptions: 'subscriptions.edit',
  orders: 'orders.edit',
  menus: 'menu.edit',
  meals: 'menu.edit',
  ingredients: 'menu.edit',
  allergens: 'menu.edit',
  nutrition: 'menu.edit',
  kitchen: 'kitchen.manage',
  production: 'kitchen.manage',
  packing: 'kitchen.manage',
  labels: 'kitchen.manage',
  inventory: 'inventory.manage',
  suppliers: 'inventory.manage',
  purchases: 'inventory.manage',
  waste: 'inventory.manage',
  deliveries: 'delivery.manage',
  payments: 'refund.manage',
  refunds: 'refund.manage',
  receipts: 'fiscalization.manage',
  addons: 'menu.edit',
  promocodes: 'promocodes.manage',
  club: 'loyalty.manage',
  bonuses: 'bonuses.adjust',
  referrals: 'loyalty.manage',
  reviews: 'reviews.manage',
  support: 'support.manage',
  notifications: 'notifications.manage',
  notificationLog: 'notifications.manage',
  exports: 'exports.create',
  employees: 'employees.manage',
  roles: 'roles.manage',
  permissions: 'roles.manage',
  audit: 'audit.view',
  settings: 'settings.manage',
};

/** Every word must match the name or the phone, so "Асель 701" also works. */
export function customerSearch(query: string): Prisma.UserWhereInput {
  const words = query.trim().split(/\s+/).filter(Boolean).slice(0, 5);
  return {
    deletedAt: null,
    AND: words.map((word) => ({
      OR: [
        { firstName: { contains: word, mode: 'insensitive' as const } },
        { lastName: { contains: word, mode: 'insensitive' as const } },
        { phone: { contains: word } },
      ],
    })),
  };
}

@Injectable()
export class AdminResourceService {
  constructor(private readonly prisma: PrismaService) {}

  async list(
    resource: string,
    permissions: string[],
    page = 1,
    pageSize = 25,
    date?: string,
    query = '',
  ) {
    const required = RESOURCE_PERMISSION[resource];
    if (!required) throw new NotFoundException('Unknown admin resource');
    if (
      !permissions.includes(required) &&
      !permissions.includes('roles.manage')
    )
      throw new ForbiddenException({
        code: 'RESOURCE_SCOPE_DENIED',
        message: `${required} is required for ${resource}`,
      });
    const take = Number.isFinite(pageSize)
      ? Math.min(100, Math.max(1, Math.floor(pageSize)))
      : 25;
    const skip =
      (Number.isFinite(page) ? Math.max(1, Math.floor(page)) - 1 : 0) * take;
    switch (resource) {
      case 'customers':
        return this.prisma.user.findMany({
          where: customerSearch(query),
          select: {
            id: true,
            phone: true,
            firstName: true,
            lastName: true,
            status: true,
            locale: true,
            createdAt: true,
            household: {
              select: {
                subscriptions: {
                  select: { status: true, currentEndDate: true },
                  orderBy: { createdAt: 'desc' },
                  take: 1,
                },
                members: {
                  where: { deletedAt: null },
                  select: {
                    id: true,
                    firstName: true,
                    birthDate: true,
                    profile: {
                      include: { activityLevel: true, dietType: true },
                    },
                    allergies: { include: { allergen: true } },
                    foodPreferences: { include: { ingredient: true } },
                  },
                  orderBy: { createdAt: 'asc' },
                },
              },
            },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'households':
        return this.prisma.household.findMany({
          select: {
            id: true,
            name: true,
            timezone: true,
            onboardingStep: true,
            onboardingDraft: {
              select: { step: true, version: true, updatedAt: true },
            },
            owner: { select: { firstName: true, lastName: true, phone: true } },
            createdAt: true,
            _count: { select: { members: true, subscriptions: true } },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'members':
        return this.prisma.householdMember.findMany({
          where: { deletedAt: null },
          select: {
            id: true,
            householdId: true,
            firstName: true,
            birthDate: true,
            updatedAt: true,
            profile: { include: { activityLevel: true, dietType: true } },
            household: {
              select: {
                owner: {
                  select: { firstName: true, lastName: true, phone: true },
                },
              },
            },
            allergies: { include: { allergen: true } },
            foodPreferences: { include: { ingredient: true } },
            status: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'tasks':
        return this.prisma.staffTask.findMany({
          orderBy: [{ status: 'asc' }, { createdAt: 'desc' }],
          select: {
            id: true,
            type: true,
            status: true,
            createdAt: true,
            resolvedAt: true,
            details: true,
            member: { select: { firstName: true } },
          },
          skip,
          take,
        });
      case 'subscriptions': {
        const subscriptions = await this.prisma.subscription.findMany({
          select: {
            id: true,
            householdId: true,
            status: true,
            startDate: true,
            currentEndDate: true,
            paidServiceDays: true,
            household: {
              select: { owner: { select: { firstName: true, phone: true } } },
            },
            serviceDays: {
              orderBy: { serviceDate: 'asc' },
              select: {
                id: true,
                serviceDate: true,
                status: true,
                transferredFrom: true,
              },
            },
            pauses: { orderBy: { startDate: 'asc' } },
            autoRenew: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
        return subscriptions.map((subscription) => ({
          ...subscription,
          summary: subscriptionSummary(subscription),
        }));
      }
      case 'orders':
      case 'deliveries':
        return this.prisma.dailyFulfillment.findMany({
          where:
            resource === 'deliveries' &&
            date &&
            /^\d{4}-\d{2}-\d{2}$/.test(date)
              ? { serviceDate: new Date(`${date}T00:00:00.000Z`) }
              : undefined,
          select: {
            id: true,
            householdId: true,
            subscriptionId: true,
            serviceDate: true,
            status: true,
            financialStatus: true,
            dispatchAt: true,
            addressSnapshot: true,
            slotSnapshot: true,
            version: true,
            household: {
              select: {
                owner: {
                  select: { firstName: true, lastName: true, phone: true },
                },
              },
            },
            events: {
              select: {
                id: true,
                type: true,
                toStatus: true,
                actorType: true,
                reason: true,
                details: true,
                createdAt: true,
              },
              orderBy: { createdAt: 'asc' },
            },
            deliveryAttempts: {
              select: {
                provider: true,
                providerReference: true,
                courierSnapshot: true,
                trackingSnapshot: true,
                etaSnapshot: true,
                status: true,
              },
              orderBy: { attemptNumber: 'desc' },
              take: 1,
            },
          },
          orderBy: [{ serviceDate: 'desc' }, { id: 'asc' }],
          skip,
          take,
        });
      case 'menus':
        return this.prisma.menuPublication.findMany({
          include: { _count: { select: { options: true } } },
          orderBy: { serviceDate: 'desc' },
          skip,
          take,
        });
      case 'meals':
        return this.prisma.meal.findMany({
          include: { translations: true },
          // The current JTK catalog precedes retained DEMO records.
          orderBy: { code: 'desc' },
          skip,
          take,
        });
      case 'ingredients':
        return this.prisma.ingredient.findMany({
          orderBy: { code: 'asc' },
          skip,
          take,
        });
      case 'allergens':
        return this.prisma.allergen.findMany({
          orderBy: { code: 'asc' },
          skip,
          take,
        });
      case 'nutrition':
        return this.prisma.nutritionRuleSet.findMany({
          include: { _count: { select: { coefficients: true } } },
          orderBy: { version: 'desc' },
          skip,
          take,
        });
      case 'kitchen':
      case 'production':
        return this.prisma.productionRevision.findMany({
          include: { _count: { select: { lines: true, packingTasks: true } } },
          orderBy: [{ serviceDate: 'desc' }, { revision: 'desc' }],
          skip,
          take,
        });
      case 'packing':
        return this.prisma.packingTask.findMany({
          include: { _count: { select: { items: true } } },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'labels':
        return this.prisma.printDocument.findMany({
          orderBy: { generatedAt: 'desc' },
          skip,
          take,
        });
      case 'inventory':
        return this.prisma.inventoryBalance.findMany({
          include: {
            ingredient: {
              select: {
                code: true,
                nameRu: true,
                inventoryUnit: true,
                minimumLevel: true,
                criticalLevel: true,
                purchaseItems: {
                  select: {
                    purchase: {
                      select: { supplier: { select: { name: true } } },
                    },
                  },
                  orderBy: { purchase: { createdAt: 'desc' } },
                  take: 1,
                },
              },
            },
            storageLocation: { select: { code: true, name: true } },
          },
          orderBy: { updatedAt: 'desc' },
          skip,
          take,
        });
      case 'suppliers':
        return this.prisma.supplier.findMany({
          orderBy: { name: 'asc' },
          skip,
          take,
        });
      case 'purchases':
        return this.prisma.supplierPurchase.findMany({
          include: {
            supplier: { select: { name: true } },
            items: {
              select: {
                id: true,
                orderedQuantity: true,
                receivedQuantity: true,
                canonicalQuantity: true,
                inputUnit: true,
                ingredient: { select: { nameRu: true, inventoryUnit: true } },
                storageLocation: { select: { name: true } },
              },
            },
            _count: { select: { items: true } },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'waste':
        return this.prisma.wasteEntry.findMany({
          include: { ingredient: { select: { code: true, nameRu: true } } },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'payments':
        return this.prisma.paymentAttempt.findMany({
          select: {
            id: true,
            purchaseId: true,
            provider: true,
            providerReference: true,
            amountKzt: true,
            status: true,
            authoritativeAt: true,
            createdAt: true,
            paymentMethod: { select: { brand: true, last4: true } },
            purchase: {
              select: {
                id: true,
                cashKzt: true,
                bonusKzt: true,
                status: true,
                household: {
                  select: {
                    owner: {
                      select: { firstName: true, lastName: true, phone: true },
                    },
                  },
                },
                quote: {
                  select: {
                    subtotalKzt: true,
                    discountKzt: true,
                    lines: {
                      select: {
                        id: true,
                        description: true,
                        quantity: true,
                        totalKzt: true,
                      },
                    },
                  },
                },
                receipts: {
                  where: { refundId: null },
                  select: {
                    id: true,
                    status: true,
                    fiscal: true,
                    externalDocumentRef: true,
                    documentUrl: true,
                  },
                  orderBy: { createdAt: 'desc' },
                  take: 1,
                },
                refunds: {
                  select: {
                    id: true,
                    status: true,
                    cashKzt: true,
                    bonusKzt: true,
                  },
                },
              },
            },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'refunds':
        return this.prisma.refund.findMany({
          select: {
            id: true,
            purchaseId: true,
            kind: true,
            status: true,
            cashKzt: true,
            bonusKzt: true,
            reason: true,
            authoritativeAt: true,
            createdAt: true,
            providerResponseSnapshot: true,
            purchase: {
              select: {
                cashKzt: true,
                bonusKzt: true,
                household: {
                  select: {
                    owner: {
                      select: { firstName: true, lastName: true, phone: true },
                    },
                  },
                },
              },
            },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'receipts':
        return this.prisma.receipt.findMany({
          select: {
            id: true,
            purchaseId: true,
            refundId: true,
            status: true,
            fiscal: true,
            provider: true,
            externalDocumentRef: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'addons':
        return this.prisma.addon.findMany({
          include: {
            category: true,
            ingredients: {
              include: {
                ingredient: {
                  include: {
                    allergens: { include: { allergen: true } },
                  },
                },
              },
            },
          },
          orderBy: { code: 'asc' },
          skip,
          take,
        });
      case 'promocodes':
        return this.prisma.promoCode.findMany({
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'club':
        return this.prisma.clubTier.findMany({
          orderBy: { thresholdPaidCycles: 'asc' },
          skip,
          take,
        });
      case 'bonuses':
        return this.prisma.bonusLedgerEntry.findMany({
          select: {
            id: true,
            householdId: true,
            type: true,
            amountKzt: true,
            reason: true,
            referenceType: true,
            referenceId: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'referrals':
        return this.prisma.referral.findMany({
          select: {
            id: true,
            referrerUserId: true,
            inviteeUserId: true,
            status: true,
            qualifiedAt: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'reviews':
        return this.prisma.mealReview.findMany({
          select: {
            id: true,
            mealId: true,
            rating: true,
            comment: true,
            locale: true,
            status: true,
            dailyOrderLineId: true,
            createdAt: true,
            meal: {
              select: {
                code: true,
                translations: { select: { locale: true, name: true } },
              },
            },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'support':
        return this.prisma.supportThread.findMany({
          select: {
            id: true,
            reason: true,
            positive: true,
            subject: true,
            status: true,
            staffUnread: true,
            lastMessageAt: true,
            owner: { select: { firstName: true, lastName: true, phone: true } },
            messages: {
              select: {
                id: true,
                authorType: true,
                body: true,
                createdAt: true,
              },
              orderBy: { createdAt: 'asc' },
              take: 30,
            },
          },
          orderBy: { lastMessageAt: 'desc' },
          skip,
          take,
        });
      case 'notifications':
        return this.prisma.notificationTemplate.findMany({
          orderBy: [
            { eventCode: 'asc' },
            { locale: 'asc' },
            { version: 'desc' },
          ],
          skip,
          take,
        });
      case 'notificationLog':
        return this.prisma.notificationOutbox.findMany({
          select: {
            id: true,
            eventCode: true,
            serviceMessage: true,
            locale: true,
            status: true,
            attempts: true,
            sentAt: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'exports':
        return this.prisma.exportJob.findMany({
          select: {
            id: true,
            reportType: true,
            format: true,
            status: true,
            progress: true,
            filters: true,
            rowCount: true,
            fileName: true,
            expiresAt: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'employees':
        return this.prisma.employee.findMany({
          include: {
            roles: {
              include: {
                role: {
                  include: {
                    permissions: {
                      include: { permission: { select: { code: true } } },
                    },
                  },
                },
              },
            },
            user: { select: { firstName: true, lastName: true } },
            credential: { select: { updatedAt: true } },
          },
          orderBy: { createdAt: 'desc' },
          skip,
          take,
        });
      case 'roles':
        return this.prisma.role.findMany({
          include: { permissions: { include: { permission: true } } },
          orderBy: { name: 'asc' },
          skip,
          take,
        });
      case 'permissions':
        return this.prisma.permission.findMany({
          orderBy: { code: 'asc' },
          skip,
          take,
        });
      case 'audit': {
        const logs = await this.prisma.auditLog.findMany({
          orderBy: { occurredAt: 'desc' },
          skip,
          take,
        });
        const actorIds = logs.flatMap((log) =>
          log.actorEmployeeId ? [log.actorEmployeeId] : [],
        );
        const actors = actorIds.length
          ? await this.prisma.employee.findMany({
              where: { id: { in: actorIds } },
              select: {
                id: true,
                phone: true,
                user: { select: { firstName: true, lastName: true } },
              },
            })
          : [];
        const names = new Map(
          actors.map((actor) => [
            actor.id,
            [actor.user?.firstName, actor.user?.lastName]
              .filter(Boolean)
              .join(' ') || actor.phone,
          ]),
        );
        return logs.map((log) => ({
          ...log,
          actorName: log.actorEmployeeId
            ? (names.get(log.actorEmployeeId) ?? 'Сотрудник')
            : 'Система',
        }));
      }
      case 'settings':
        return this.prisma.systemSetting.findMany({
          orderBy: [{ groupCode: 'asc' }, { key: 'asc' }, { version: 'desc' }],
          skip,
          take,
        });
      default:
        throw new NotFoundException('Unknown admin resource');
    }
  }
}
