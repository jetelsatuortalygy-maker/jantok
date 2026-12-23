import { Injectable, OnApplicationBootstrap } from '@nestjs/common';
import {
  AgeGroup,
  BusinessRuleStatus,
  NutritionRuleStatus,
} from '@prisma/client';
import { PrismaService } from '../../database/prisma.service.js';
import { hashPassword } from '../auth/password.js';
import { seedPresentationFood } from '../nutrition/demo-food-seed.js';

const demoStaffPhones = [
  '+77000000003',
  '+77000000004',
  ...Array.from({ length: 8 }, (_, index) => `+7700000010${index + 1}`),
];

@Injectable()
export class BootstrapService implements OnApplicationBootstrap {
  constructor(private readonly prisma: PrismaService) {}
  async onApplicationBootstrap() {
    const permissionCodes = [
      'staff.access',
      'pricing.manage',
      'cutoff.override',
      'refund.manage',
      'fiscalization.manage',
      'loyalty.manage',
      'daily_order.manage',
      'delivery.manage',
      'kitchen.manage',
      'inventory.manage',
      'users.view',
      'users.edit',
      'subscriptions.create',
      'subscriptions.edit',
      'subscriptions.cancel',
      'orders.edit',
      'payments.refund',
      'menu.edit',
      'analytics.view',
      'exports.create',
      'promocodes.manage',
      'support.manage',
      'reviews.manage',
      'notifications.manage',
      'employees.manage',
      'roles.manage',
      'settings.manage',
      'bonuses.adjust',
      'audit.view',
    ];
    const permissions = new Map<string, { id: string }>();
    for (const code of permissionCodes) {
      const permission = await this.prisma.permission.upsert({
        where: { code },
        create: { code },
        update: {},
      });
      permissions.set(code, permission);
    }
    const roleDefinitions: Record<
      string,
      { name: string; permissions: string[] }
    > = {
      SUPER_ADMIN: { name: 'Super Admin', permissions: permissionCodes },
      ADMIN: {
        name: 'Admin',
        permissions: permissionCodes.filter(
          (code) =>
            !['roles.manage', 'employees.manage', 'audit.view'].includes(code),
        ),
      },
      KITCHEN_MANAGER: {
        name: 'Kitchen Manager',
        permissions: [
          'staff.access',
          'menu.edit',
          'kitchen.manage',
          'inventory.manage',
        ],
      },
      KITCHEN_WORKER: {
        name: 'Kitchen Worker',
        permissions: ['staff.access', 'kitchen.manage'],
      },
      PACKING_WORKER: {
        name: 'Packing Worker',
        permissions: ['staff.access', 'kitchen.manage'],
      },
      SUPPORT: {
        name: 'Support',
        permissions: [
          'staff.access',
          'users.view',
          'orders.edit',
          'support.manage',
          'reviews.manage',
        ],
      },
      MARKETING: {
        name: 'Marketing',
        permissions: [
          'staff.access',
          'analytics.view',
          'promocodes.manage',
          'loyalty.manage',
          'notifications.manage',
        ],
      },
      FINANCE: {
        name: 'Finance',
        permissions: [
          'staff.access',
          'payments.refund',
          'refund.manage',
          'fiscalization.manage',
          'analytics.view',
          'exports.create',
        ],
      },
      ANALYST: {
        name: 'Analyst',
        permissions: ['staff.access', 'analytics.view', 'exports.create'],
      },
    };
    const roles = new Map<string, { id: string }>();
    for (const [code, definition] of Object.entries(roleDefinitions)) {
      const role = await this.prisma.role.upsert({
        where: { code },
        create: { code, name: definition.name },
        update: { name: definition.name },
      });
      roles.set(code, role);
      for (const permissionCode of definition.permissions) {
        const permission = permissions.get(permissionCode)!;
        await this.prisma.rolePermission.upsert({
          where: {
            roleId_permissionId: {
              roleId: role.id,
              permissionId: permission.id,
            },
          },
          create: { roleId: role.id, permissionId: permission.id },
          update: {},
        });
      }
    }
    const isLocal = ['local', 'test'].includes(process.env.APP_ENV ?? 'local');
    const configuredPhones = isLocal
      ? (process.env.LOCAL_DEMO_ADMIN_PHONES ?? '')
      : `${process.env.SUPER_ADMIN_PHONE_1 ?? ''},${process.env.SUPER_ADMIN_PHONE_2 ?? ''}`;
    const phones = configuredPhones
      .split(',')
      .map((x) => x.trim())
      .filter(Boolean);
    for (const phone of phones) {
      const employee = await this.prisma.employee.upsert({
        where: { phone },
        create: { phone, status: 'ACTIVE' },
        update: {},
      });
      await this.prisma.employeeRole.upsert({
        where: {
          employeeId_roleId: {
            employeeId: employee.id,
            roleId: roles.get('SUPER_ADMIN')!.id,
          },
        },
        create: {
          employeeId: employee.id,
          roleId: roles.get('SUPER_ADMIN')!.id,
        },
        update: {},
      });
    }
    // Demo staff numbers belong to nobody here, so with real SMS they must not
    // keep access to the admin.
    if ((process.env.OTP_PROVIDER_MODE ?? 'local') !== 'local')
      await this.prisma.employee.updateMany({
        where: {
          phone: {
            in: demoStaffPhones.filter((phone) => !phones.includes(phone)),
          },
        },
        data: { status: 'SUSPENDED' },
      });
    if (
      isLocal &&
      String(process.env.DEMO_SEED_ENABLED ?? 'false').toLowerCase() === 'true'
    ) {
      const fixtureEmployees = [
        { phone: '+77000000101', role: 'KITCHEN_MANAGER' },
        { phone: '+77000000102', role: 'PACKING_WORKER' },
        { phone: '+77000000103', role: 'SUPPORT' },
        { phone: '+77000000104', role: 'FINANCE' },
        { phone: '+77000000105', role: 'MARKETING' },
        { phone: '+77000000106', role: 'ADMIN' },
        { phone: '+77000000107', role: 'KITCHEN_WORKER' },
        { phone: '+77000000108', role: 'ANALYST' },
      ];
      for (const fixture of fixtureEmployees) {
        if ((process.env.OTP_PROVIDER_MODE ?? 'local') !== 'local') break;
        const employee = await this.prisma.employee.upsert({
          where: { phone: fixture.phone },
          create: { phone: fixture.phone, status: 'ACTIVE' },
          update: { status: 'ACTIVE' },
        });
        await this.prisma.employeeRole.upsert({
          where: {
            employeeId_roleId: {
              employeeId: employee.id,
              roleId: roles.get(fixture.role)!.id,
            },
          },
          create: {
            employeeId: employee.id,
            roleId: roles.get(fixture.role)!.id,
          },
          update: {},
        });
      }
      const demoStaffPassword = process.env.DEMO_STAFF_PASSWORD;
      if (demoStaffPassword) {
        const passwordHash = await hashPassword(demoStaffPassword);
        for (const phone of [
          ...phones,
          ...fixtureEmployees.map((fixture) => fixture.phone),
        ]) {
          const user = await this.prisma.user.upsert({
            where: { phone },
            create: {
              phone,
              passwordHash,
              firstName: 'Тестовый',
              lastName: 'сотрудник',
              locale: 'ru',
              referralCode: `STAFF${phone.slice(-4)}`,
              household: { create: { name: 'DEMO STAFF' } },
            },
            update: { passwordHash },
          });
          await this.prisma.employee.update({
            where: { phone },
            data: { userId: user.id, status: 'ACTIVE' },
          });
        }
      }
      await this.seedReferenceData();
      await seedPresentationFood(this.prisma);
    }
  }
  private async seedReferenceData() {
    await this.prisma.storageLocation.upsert({
      where: { code: 'MAIN' },
      create: { code: 'MAIN', name: 'Основной склад кухни', active: true },
      update: { active: true },
    });
    const pushEvents = [
      'ORDER_IN_PRODUCTION',
      'COURIER_DEPARTED',
      'DELIVERY_APPROACHING',
      'TOMORROW_MENU_AVAILABLE',
      'CUTOFF_REMINDER',
      'RENEWAL_NOTICE',
      'PAYMENT_RESULT',
      'ORDER_PROBLEM',
      'SUPPORT_REPLY',
    ];
    const pushText: Record<string, Record<string, [string, string]>> = {
      kk: {
        default: ['JanTok', 'Қосымшада жаңарту бар.'],
        SUPPORT_REPLY: ['JanTok қолдауы', 'Өтінішіңізге жаңа жауап келді.'],
      },
      ru: {
        default: ['JanTok', 'В приложении есть обновление.'],
        SUPPORT_REPLY: [
          'Поддержка JanTok',
          'В обращении появился новый ответ.',
        ],
      },
      en: {
        default: ['JanTok', 'There is an update in the app.'],
        SUPPORT_REPLY: [
          'JanTok Support',
          'Your support thread has a new reply.',
        ],
      },
    };
    for (const eventCode of pushEvents)
      for (const locale of ['kk', 'ru', 'en']) {
        const [titleTemplate, bodyTemplate] =
          pushText[locale][eventCode] ?? pushText[locale].default;
        await this.prisma.notificationTemplate.upsert({
          where: {
            eventCode_locale_version: { eventCode, locale, version: 1 },
          },
          create: {
            eventCode,
            locale,
            version: 1,
            status: 'DEMO',
            titleTemplate,
            bodyTemplate,
          },
          update: {},
        });
      }
    for (const [sortOrder, code] of ['LOW', 'MEDIUM', 'HIGH'].entries())
      await this.prisma.activityLevel.upsert({
        where: { code },
        create: { code, sortOrder, nameKk: code, nameRu: code, nameEn: code },
        update: {},
      });
    await this.prisma.sportType.upsert({
      where: { code: 'OTHER' },
      create: {
        code: 'OTHER',
        nameKk: 'Басқа',
        nameRu: 'Другое',
        nameEn: 'Other',
      },
      update: {},
    });
    await this.prisma.dietType.upsert({
      where: { code: 'BALANCED' },
      create: {
        code: 'BALANCED',
        nameKk: 'Теңгерімді',
        nameRu: 'Сбалансированный',
        nameEn: 'Balanced',
      },
      update: {},
    });
    const groups = [
      AgeGroup.AGE_0_5,
      AgeGroup.AGE_6_12,
      AgeGroup.AGE_13_17,
      AgeGroup.AGE_18_PLUS,
    ];
    for (const [index, ageGroup] of groups.entries()) {
      const rule = await this.prisma.nutritionRuleSet.upsert({
        where: { version: index + 1 },
        create: {
          version: index + 1,
          status: NutritionRuleStatus.DEMO,
          ageGroup,
          disclaimerKk: 'Медициналық норма емес',
          disclaimerRu: 'Не является медицинской нормой',
          disclaimerEn: 'Not a medical standard',
        },
        update: {},
      });
      const values = {
        base_kcal: 500 + index * 150,
        weight_kcal_per_kg: 10,
        height_kcal_per_cm: 4,
        age_kcal_per_year: 2,
        activity_multiplier_LOW: 0.9,
        activity_multiplier_MEDIUM: 1,
        activity_multiplier_HIGH: 1.1,
        goal_multiplier_LOSE_WEIGHT: 0.9,
        goal_multiplier_MAINTAIN: 1,
        goal_multiplier_GAIN_WEIGHT: 1.1,
        goal_multiplier_SPORT: 1.1,
        sport_kcal_per_hour: 25,
        sport_intensity_NONE: 0,
        sport_intensity_LIGHT: 0.75,
        sport_intensity_MODERATE: 1,
        sport_intensity_HIGH: 1.25,
        protein_ratio: 0.2,
        fat_ratio: 0.3,
        carb_ratio: 0.5,
      };
      for (const [key, value] of Object.entries(values))
        await this.prisma.nutritionCoefficient.upsert({
          where: { ruleSetId_key: { ruleSetId: rule.id, key } },
          create: { ruleSetId: rule.id, key, value },
          update: { value },
        });
    }
    await this.prisma.cutoffPolicy.upsert({
      where: { version: 1 },
      create: { version: 1, status: BusinessRuleStatus.DEMO },
      update: {},
    });
    await this.prisma.pricingRuleSet.upsert({
      where: { version: 2 },
      create: {
        version: 2,
        status: BusinessRuleStatus.DEMO,
        adultMonthlyKzt: 70000,
        teenMonthlyKzt: 45000,
        childMonthlyKzt: 45000,
        infantMonthlyKzt: 45000,
        secondMemberDiscountBps: 0,
        thirdPlusDiscountBps: 0,
        guestDayKzt: 1200,
      },
      update: {},
    });
    await this.prisma.loyaltySettings.upsert({
      where: { version: 2 },
      create: {
        version: 2,
        status: BusinessRuleStatus.DEMO,
        welcomeBonusBps: 0,
        cashbackBonusBps: 1000,
        bonusKztPerUnit: 1,
        maxRedemptionBps: 10000,
        welcomeBase: 'CASH_AFTER_DISCOUNTS',
        allowMultiplePromos: false,
        partialRefundKeepsClubCycle: false,
      },
      update: {},
    });
    for (const tier of [
      { code: 'DEMO_REF_1', minQualifiedReferrals: 1, rewardBps: 200 },
      { code: 'DEMO_REF_3', minQualifiedReferrals: 3, rewardBps: 500 },
      { code: 'DEMO_REF_5', minQualifiedReferrals: 5, rewardBps: 1000 },
    ])
      await this.prisma.referralTier.upsert({
        where: { code: tier.code },
        create: { ...tier, status: BusinessRuleStatus.DEMO },
        update: {},
      });
    for (const tier of [
      {
        code: 'DEMO_MEMBER',
        thresholdPaidCycles: 3,
        nameKk: 'Қатысушы',
        nameRu: 'Участник',
        nameEn: 'Member',
      },
      {
        code: 'DEMO_SILVER',
        thresholdPaidCycles: 6,
        nameKk: 'Күміс',
        nameRu: 'Серебро',
        nameEn: 'Silver',
      },
      {
        code: 'DEMO_GOLD',
        thresholdPaidCycles: 12,
        nameKk: 'Алтын',
        nameRu: 'Золото',
        nameEn: 'Gold',
      },
      {
        code: 'DEMO_PLATINUM',
        thresholdPaidCycles: 24,
        nameKk: 'Платина',
        nameRu: 'Платина',
        nameEn: 'Platinum',
      },
    ])
      await this.prisma.clubTier.upsert({
        where: { code: tier.code },
        create: {
          ...tier,
          status: BusinessRuleStatus.DEMO,
          benefits: { demo: true },
        },
        update: {},
      });
  }
}
