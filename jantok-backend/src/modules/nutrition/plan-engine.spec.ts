import { describe, expect, it } from 'vitest';
import {
  amountGrams,
  chooseDay,
  recipeNutrition,
  type Candidate,
} from './plan-engine.js';
import { DEMO_EXTRAS, DEMO_INGREDIENTS, DEMO_MEALS } from './demo-food-data.js';
import { demoRecipeNutrition, normalizeCatalogText } from './demo-food-seed.js';

describe('presentation food catalog', () => {
  it('has 30 distinct complete recipes and 12 extras with quantities matching their output', () => {
    expect(DEMO_MEALS).toHaveLength(30);
    expect(DEMO_EXTRAS).toHaveLength(12);
    expect(
      new Set([...DEMO_MEALS, ...DEMO_EXTRAS].map((r) => r.code)).size,
    ).toBe(42);
    for (const recipe of [...DEMO_MEALS, ...DEMO_EXTRAS]) {
      expect(
        Object.values(recipe.parts).reduce((a, b) => a + b, 0),
        recipe.code,
      ).toBe(recipe.grams);
      expect(recipe.names.every(Boolean)).toBe(true);
      expect(recipe.descriptions.every(Boolean)).toBe(true);
      const nutrients = demoRecipeNutrition(recipe);
      expect(nutrients.caloriesKcal).toBeGreaterThan(0);
      expect(nutrients.weightGrams).toBe(recipe.grams);
    }
  });
  it('preserves milk protein in lactose-free milk and expands pesto and hummus ingredients', () => {
    expect(
      DEMO_INGREDIENTS.find((i) => i[0] === 'LACTOSEFREE_MILK')![8],
    ).toContain('MILK');
    expect(DEMO_MEALS.find((r) => r.code === 'JTK_L10')!.parts).toHaveProperty(
      'WALNUT',
    );
    expect(DEMO_MEALS.find((r) => r.code === 'JTK_L10')!.parts).toHaveProperty(
      'CHEESE',
    );
    expect(DEMO_EXTRAS.find((r) => r.code === 'JTK_X11')!.parts).toHaveProperty(
      'SESAME',
    );
  });
  it('covers each presentation day with two alternatives per slot for individual milk, egg and wheat restrictions', () => {
    for (let day = 0; day < 90; day++)
      for (const slot of ['B', 'L', 'D'])
        for (const allergen of ['MILK', 'EGG', 'WHEAT']) {
          const available = DEMO_MEALS.filter(
            (r) =>
              r.code[4] === slot &&
              Number(r.code.slice(-2)) - 1 !== day % 10 &&
              Number(r.code.slice(-2)) - 1 !== (day + 4) % 10,
          );
          const allowed = available.filter(
            (r) =>
              !Object.keys(r.parts).some((code) =>
                DEMO_INGREDIENTS.find((i) => i[0] === code)![8]?.includes(
                  allergen,
                ),
              ),
          );
          expect(
            allowed.length,
            `${day}/${slot}/${allergen}`,
          ).toBeGreaterThanOrEqual(2);
        }
  });
  it('normalizes case and spacing while retaining Kazakh characters', () => {
    expect(normalizeCatalogText('  СҮТ  ')).toBe('сүт');
    expect(normalizeCatalogText('СҮТ')).not.toBe(normalizeCatalogText('СУТ'));
  });
});
describe('recipe units and planning', () => {
  const ingredient = {
    caloriesPer100g: 200,
    proteinPer100g: 10,
    fatPer100g: 5,
    carbPer100g: 25,
    densityGramsPerMl: 1.1,
  };
  it('normalizes kilograms and millilitres and rejects unknown piece weight', () => {
    expect(amountGrams(0.1, 'kg', ingredient)).toBe(100);
    expect(amountGrams(100, 'ml', ingredient)).toBeCloseTo(110);
    expect(() => amountGrams(1, 'piece', ingredient)).toThrow(
      'verified weight',
    );
    expect(() =>
      amountGrams(100, 'ml', { ...ingredient, densityGramsPerMl: null }),
    ).toThrow('density');
    expect(
      recipeNutrition([{ amount: 0.1, unit: 'kg', ingredient }], 1.2),
    ).toEqual({
      weightGrams: 120,
      caloriesKcal: 240,
      proteinGrams: 12,
      fatGrams: 6,
      carbGrams: 30,
    });
  });
  const candidate = (code: string, disliked = 0): Candidate => ({
    mealId: code,
    code,
    mealType: 'BREAKFAST',
    portion: 'STANDARD',
    portionScale: 1,
    nutrition: {
      weightGrams: 200,
      caloriesKcal: 600,
      proteinGrams: 30,
      fatGrams: 20,
      carbGrams: 60,
    },
    preferred: 0,
    disliked,
    reasonCodes: [],
  });
  const target = {
    caloriesKcal: 1800,
    proteinGrams: 90,
    fatGrams: 60,
    carbGrams: 180,
  };
  it('uses stable choices, avoids dislikes and rotates equal candidates', () => {
    const groups = [
      [candidate('a', 1), candidate('b')],
      [candidate('c'), candidate('d')],
      [candidate('e'), candidate('f')],
    ];
    const first = chooseDay(groups, target, []);
    expect(first.map((x) => x.mealId)).toEqual(['b', 'c', 'e']);
    expect(chooseDay(groups, target, [])).toEqual(first);
    const next = chooseDay(groups, target, [first.map((x) => x.mealId)]);
    expect(next.map((x) => x.mealId)).toEqual(['b', 'd', 'f']);
  });
  it('marks unavoidable dislikes and refuses a missing meal slot', () => {
    expect(
      chooseDay(
        [[candidate('a', 1)], [candidate('b')], [candidate('c')]],
        target,
        [],
      )[0].reasonCodes,
    ).toContain('DISLIKED_INGREDIENT_CONFIRMATION_REQUIRED');
    expect(() =>
      chooseDay([[candidate('a')], [], [candidate('c')]], target, []),
    ).toThrow('every required meal slot');
  });
});
