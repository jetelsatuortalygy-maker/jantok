import { Injectable } from '@nestjs/common';
import { BusinessRuleStatus, MenuPublicationStatus } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service.js';
import { CutoffService } from '../cutoff/cutoff.service.js';

export const PUBLIC_LOCALES = ['ru', 'kk', 'en'] as const;
export type PublicLocale = (typeof PUBLIC_LOCALES)[number];

/**
 * Three customer-facing programs. Internally they are the nutrition goals the
 * per-member algorithm already understands, so a choice here only sets the
 * starting goal; portions are still calculated from each member's profile.
 */
export const PUBLIC_PROGRAMS = [
  {
    code: 'BALANCED',
    goal: 'MAINTAIN',
    title: { ru: 'Сбалансированное', kk: 'Теңгерімді', en: 'Balanced' },
    description: {
      ru: 'Обычная домашняя норма: держать вес и энергию.',
      kk: 'Күнделікті үй нормасы: салмақ пен қуатты сақтау.',
      en: 'Everyday portions that keep weight and energy steady.',
    },
  },
  {
    code: 'LIGHT',
    goal: 'LOSE_WEIGHT',
    title: { ru: 'Лёгкое', kk: 'Жеңіл', en: 'Light' },
    description: {
      ru: 'Порции примерно на 10% легче нормы, чтобы мягко снижать вес.',
      kk: 'Салмақты біртіндеп азайту үшін порция нормадан шамамен 10% жеңіл.',
      en: 'About 10% lighter than maintenance for gentle weight loss.',
    },
  },
  {
    code: 'HEARTY',
    goal: 'GAIN_WEIGHT',
    title: { ru: 'Сытное', kk: 'Тойымды', en: 'Hearty' },
    description: {
      ru: 'Порции примерно на 10% больше нормы: для спорта и набора веса.',
      kk: 'Спорт пен салмақ қосу үшін порция нормадан шамамен 10% көп.',
      en: 'About 10% above maintenance for sport and weight gain.',
    },
  },
] as const;

const MEAL_TYPES = ['BREAKFAST', 'LUNCH', 'DINNER'] as const;
const MEALS_PER_TYPE = 24;
const NAME_FIELDS = { ru: 'nameRu', kk: 'nameKk', en: 'nameEn' } as const;

/**
 * `online`: the payment provider confirms payments by itself. `linkUrl`: the
 * acquirer's hosted page; staff confirm such a payment by hand.
 */
function paymentOptions() {
  const link = process.env.PAYMENT_LINK_URL?.trim() ?? '';
  return {
    online: (process.env.PAYMENT_PROVIDER_MODE ?? 'local') !== 'unconfigured',
    linkUrl: link.startsWith('https://') ? link : null,
  };
}

function pickLocale(value?: string): PublicLocale {
  return (PUBLIC_LOCALES as readonly string[]).includes(value ?? '')
    ? (value as PublicLocale)
    : 'ru';
}

@Injectable()
export class PublicCatalogService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly cutoff: CutoffService,
  ) {}

  async catalog(rawLocale?: string, now = new Date()) {
    const locale = pickLocale(rawLocale);
    const status =
      process.env.APP_ENV === 'production'
        ? BusinessRuleStatus.ACTIVE
        : BusinessRuleStatus.DEMO;
    const [rules, policy, meals] = await Promise.all([
      this.prisma.pricingRuleSet.findFirst({
        where: {
          status,
          OR: [{ effectiveFrom: null }, { effectiveFrom: { lte: now } }],
        },
        orderBy: { version: 'desc' },
      }),
      this.cutoff.currentPolicy(now).catch(() => null),
      this.menuMeals(locale, now),
    ]);
    return {
      locale,
      currency: 'KZT',
      payment: paymentOptions(),
      serviceDays: policy?.serviceDaysPerCycle ?? null,
      prices: rules
        ? {
            adultMonthlyKzt: rules.adultMonthlyKzt,
            teenMonthlyKzt: rules.teenMonthlyKzt,
            childMonthlyKzt: rules.childMonthlyKzt,
            infantMonthlyKzt: rules.infantMonthlyKzt,
            adultDailyKzt: rules.adultDailyKzt,
            minorDailyKzt: rules.minorDailyKzt,
            secondMemberDiscountBps: rules.secondMemberDiscountBps,
            thirdPlusDiscountBps: rules.thirdPlusDiscountBps,
          }
        : null,
      programs: PUBLIC_PROGRAMS.map((program) => ({
        code: program.code,
        goal: program.goal,
        title: program.title[locale],
        description: program.description[locale],
      })),
      meals,
    };
  }

  private async menuMeals(locale: PublicLocale, now: Date) {
    const today = new Date(now.toISOString().slice(0, 10));
    const options = await this.prisma.publishedMenuOption.findMany({
      where: {
        publication: {
          status: {
            in: [MenuPublicationStatus.PUBLISHED, MenuPublicationStatus.LOCKED],
          },
          serviceDate: { gte: today },
        },
        meal: { active: true },
      },
      orderBy: [{ publication: { serviceDate: 'asc' } }, { sortOrder: 'asc' }],
      distinct: ['mealId'],
      take: 200,
      select: { mealId: true },
    });
    const ids = [...new Set(options.map((item) => item.mealId))];
    const rows = await this.prisma.meal.findMany({
      where: ids.length ? { id: { in: ids } } : { active: true },
      take: ids.length ? undefined : 60,
      orderBy: { code: 'asc' },
      select: {
        id: true,
        mealType: true,
        caloriesKcal: true,
        proteinGrams: true,
        fatGrams: true,
        carbGrams: true,
        photoUrl: true,
        ratingAverage: true,
        ratingCount: true,
        translations: {
          select: { locale: true, name: true, description: true },
        },
        servingWeightGrams: true,
        ingredients: {
          orderBy: { amount: 'desc' },
          select: {
            ingredient: {
              select: {
                nameRu: true,
                nameKk: true,
                nameEn: true,
                allergens: {
                  select: {
                    allergen: {
                      select: {
                        code: true,
                        nameRu: true,
                        nameKk: true,
                        nameEn: true,
                      },
                    },
                  },
                },
              },
            },
          },
        },
      },
    });
    const nameField = NAME_FIELDS[locale];
    const byType = new Map<string, unknown[]>();
    for (const meal of rows) {
      const list = byType.get(meal.mealType) ?? [];
      if (list.length >= MEALS_PER_TYPE) continue;
      const text =
        meal.translations.find((item) => item.locale === locale) ??
        meal.translations.find((item) => item.locale === 'ru') ??
        meal.translations[0];
      if (!text) continue;
      const allergens = new Map(
        meal.ingredients.flatMap((item) =>
          item.ingredient.allergens.map(({ allergen }) => [
            allergen.code,
            { code: allergen.code, name: allergen[nameField] },
          ]),
        ),
      );
      list.push({
        id: meal.id,
        mealType: meal.mealType,
        name: text.name,
        description: text.description,
        caloriesKcal: meal.caloriesKcal,
        proteinGrams: Number(meal.proteinGrams),
        fatGrams: Number(meal.fatGrams),
        carbGrams: Number(meal.carbGrams),
        servingWeightGrams: meal.servingWeightGrams,
        ingredients: meal.ingredients.map((item) => item.ingredient[nameField]),
        allergens: [...allergens.values()],
        photoUrl: meal.photoUrl,
        rating: meal.ratingCount ? Number(meal.ratingAverage) : null,
      });
      byType.set(meal.mealType, list);
    }
    return MEAL_TYPES.flatMap((type) => byType.get(type) ?? []);
  }
}
