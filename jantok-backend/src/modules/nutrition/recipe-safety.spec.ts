import { describe, expect, it, vi } from 'vitest';
import { NutritionService } from './nutrition.service.js';
const ingredient = (id: string, allergen?: string) => ({
  id,
  isHalal: true,
  verified: true,
  tags: [],
  allergens: allergen ? [{ allergenId: allergen }] : [],
});
function setup() {
  const meal = {
    active: true,
    isHalal: true,
    compositionVerified: true,
    ingredients: [
      {
        ingredientId: 'rice',
        removable: false,
        ingredient: ingredient('rice'),
      },
    ],
    allergenRisks: [] as { allergenId: string; riskType: string }[],
  };
  const db = {
    meal: { findUnique: vi.fn().mockResolvedValue(meal) },
    ingredient: { findMany: vi.fn().mockResolvedValue([]) },
    addon: { findMany: vi.fn().mockResolvedValue([]) },
  };
  const service = new NutritionService(db as never, {} as never);
  const member = {
    profile: {
      questionnaireCompletedAt: new Date(),
      allergyDeclarationStatus: 'DECLARED',
      dietType: { excludedTags: [] },
    },
    allergies: [{ allergenId: 'milk', requiresReview: false, freeText: null }],
  };
  return { meal, db, service, member };
}
describe('canonical recipe restriction checks', () => {
  it('rejects milk hidden in a sauce and in a separately added extra', async () => {
    const { meal, db, service, member } = setup();
    meal.ingredients.push({
      ingredientId: 'sauce',
      removable: false,
      ingredient: ingredient('sauce', 'milk'),
    });
    expect(
      (await service.evaluate(member as never, 'meal', [], [], [])).safe,
    ).toBe(false);
    meal.ingredients.pop();
    db.addon.findMany.mockResolvedValue([
      {
        id: 'lactosefree',
        verified: true,
        isHalal: true,
        ingredients: [{ ingredient: ingredient('lactosefree', 'milk') }],
      },
    ] as never);
    expect(
      (await service.evaluate(member as never, 'meal', [], [], ['lactosefree']))
        .safe,
    ).toBe(false);
  });
  it('does not remove a cross-contact declaration when an ingredient is removed', async () => {
    const { meal, service, member } = setup();
    meal.ingredients[0].removable = true;
    meal.allergenRisks = [{ allergenId: 'milk', riskType: 'CROSS_CONTACT' }];
    const result = await service.evaluate(
      member as never,
      'meal',
      ['rice'],
      [],
      [],
    );
    expect(result.reasons).toContain('MEAL_ALLERGEN_CROSS_CONTACT:milk');
  });
  it('blocks unclassified free text and unfinished questionnaires', async () => {
    const { service, member } = setup();
    member.allergies = [
      { allergenId: '', requiresReview: true, freeText: 'unknown' },
    ] as never;
    expect(
      (await service.evaluate(member as never, 'meal', [], [], [])).reasons,
    ).toContain('UNCLASSIFIED_ALLERGY_REQUIRES_REVIEW');
    member.profile.questionnaireCompletedAt = null as never;
    expect(
      (await service.evaluate(member as never, 'meal', [], [], [])).reasons,
    ).toContain('QUESTIONNAIRE_INCOMPLETE');
  });
});
