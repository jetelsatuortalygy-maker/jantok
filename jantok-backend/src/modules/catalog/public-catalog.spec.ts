import { describe, expect, it, vi } from 'vitest';
import { PublicCatalogService } from './public-catalog.service.js';

function service(options: { mealId: string }[] = []) {
  const meal = (id: string, mealType: string, locales: string[]) => ({
    id,
    mealType,
    caloriesKcal: 400,
    proteinGrams: '20.5',
    fatGrams: '10',
    carbGrams: '50',
    photoUrl: null,
    servingWeightGrams: 250,
    ingredients: [
      {
        ingredient: {
          nameRu: 'Молоко',
          nameKk: 'Сүт',
          nameEn: 'Milk',
          allergens: [
            {
              allergen: {
                code: 'MILK',
                nameRu: 'Молоко',
                nameKk: 'Сүт',
                nameEn: 'Milk',
              },
            },
          ],
        },
      },
    ],
    ratingAverage: '4.5',
    ratingCount: 0,
    translations: locales.map((locale) => ({
      locale,
      name: `${id}-${locale}`,
      description: null,
    })),
  });
  const prisma = {
    pricingRuleSet: {
      findFirst: vi.fn().mockResolvedValue({
        adultMonthlyKzt: 150000,
        teenMonthlyKzt: 120000,
        childMonthlyKzt: 90000,
        infantMonthlyKzt: 60000,
        secondMemberDiscountBps: 500,
        thirdPlusDiscountBps: 1000,
        guestDayKzt: 6000,
        id: 'secret-rule-id',
      }),
    },
    publishedMenuOption: { findMany: vi.fn().mockResolvedValue(options) },
    meal: {
      findMany: vi
        .fn()
        .mockResolvedValue([
          meal('d1', 'DINNER', ['ru']),
          meal('b1', 'BREAKFAST', ['ru', 'kk']),
          meal('x', 'LUNCH', []),
        ]),
    },
  };
  const cutoff = {
    currentPolicy: vi.fn().mockResolvedValue({ serviceDaysPerCycle: 30 }),
  };
  return {
    prisma,
    svc: new PublicCatalogService(prisma as never, cutoff as never),
  };
}

describe('PublicCatalogService', () => {
  it('returns prices, three programs and localized meals only', async () => {
    const { svc } = service();
    const result = await svc.catalog('kk');
    expect(result.prices).toEqual({
      adultMonthlyKzt: 150000,
      teenMonthlyKzt: 120000,
      childMonthlyKzt: 90000,
      infantMonthlyKzt: 60000,
      secondMemberDiscountBps: 500,
      thirdPlusDiscountBps: 1000,
    });
    expect(result.serviceDays).toBe(30);
    expect(result.programs.map((p) => p.code)).toEqual([
      'BALANCED',
      'LIGHT',
      'HEARTY',
    ]);
    expect(result.programs[0].title).toBe('Теңгерімді');
    expect(result.meals.map((m) => (m as { name: string }).name)).toEqual([
      'b1-kk',
      'd1-ru',
    ]);
    expect(result.meals[0]).toMatchObject({
      proteinGrams: 20.5,
      rating: null,
      ingredients: ['Сүт'],
      allergens: [{ code: 'MILK', name: 'Сүт' }],
    });
    expect(result.payment).toEqual({ online: true, linkUrl: null });
  });

  it('falls back to ru for unknown locales and limits to published meals', async () => {
    const { svc, prisma } = service([{ mealId: 'b1' }, { mealId: 'b1' }]);
    const result = await svc.catalog('<script>');
    expect(result.locale).toBe('ru');
    expect(prisma.meal.findMany.mock.calls[0][0].where).toEqual({
      id: { in: ['b1'] },
    });
  });
});
