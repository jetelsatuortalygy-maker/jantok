import { UnprocessableEntityException } from '@nestjs/common';

export const PLAN_POLICY_VERSION = 'demo-plan-v1';
export const PORTIONS = [
  { code: 'SMALL', scale: 0.8 },
  { code: 'STANDARD', scale: 1 },
  { code: 'LARGE', scale: 1.2 },
] as const;
export type Nutrients = {
  weightGrams: number;
  caloriesKcal: number;
  proteinGrams: number;
  fatGrams: number;
  carbGrams: number;
};
export type NutrientIngredient = {
  caloriesPer100g: unknown;
  proteinPer100g: unknown;
  fatPer100g: unknown;
  carbPer100g: unknown;
  densityGramsPerMl?: unknown;
};
export const emptyNutrition = (): Nutrients => ({
  weightGrams: 0,
  caloriesKcal: 0,
  proteinGrams: 0,
  fatGrams: 0,
  carbGrams: 0,
});
export function amountGrams(
  amount: unknown,
  unit: string,
  ingredient: NutrientIngredient,
) {
  const value = Number(amount);
  if (!Number.isFinite(value) || value < 0)
    throw new UnprocessableEntityException('Invalid recipe quantity');
  const u = unit.toLowerCase();
  if (u === 'g') return value;
  if (u === 'kg') return value * 1000;
  if (u === 'mg') return value / 1000;
  if (u === 'ml' || u === 'l') {
    const density = Number(ingredient.densityGramsPerMl);
    if (!Number.isFinite(density) || density <= 0)
      throw new UnprocessableEntityException('Ingredient density is required');
    return value * density * (u === 'l' ? 1000 : 1);
  }
  throw new UnprocessableEntityException(
    `Recipe unit ${unit} requires a verified weight`,
  );
}
export function recipeNutrition(
  items: { amount: unknown; unit: string; ingredient: NutrientIngredient }[],
  scale = 1,
): Nutrients {
  const n = emptyNutrition();
  for (const item of items) {
    const grams = amountGrams(item.amount, item.unit, item.ingredient) * scale;
    n.weightGrams += grams;
    for (const [output, input] of [
      ['caloriesKcal', 'caloriesPer100g'],
      ['proteinGrams', 'proteinPer100g'],
      ['fatGrams', 'fatPer100g'],
      ['carbGrams', 'carbPer100g'],
    ] as const) {
      const value = Number(item.ingredient[input]);
      if (
        item.ingredient[input] == null ||
        !Number.isFinite(value) ||
        value < 0
      )
        throw new UnprocessableEntityException(
          'Incomplete ingredient nutrition',
        );
      n[output] += (value * grams) / 100;
    }
  }
  return roundNutrition(n);
}
export function roundNutrition(n: Nutrients): Nutrients {
  return Object.fromEntries(
    Object.entries(n).map(([key, value]) => [
      key,
      key === 'caloriesKcal'
        ? Math.round(value)
        : Math.round(value * 100) / 100,
    ]),
  ) as Nutrients;
}
export function sumNutrition(items: Nutrients[]): Nutrients {
  const result = emptyNutrition();
  for (const n of items)
    for (const key of Object.keys(result) as (keyof Nutrients)[])
      result[key] += n[key];
  return roundNutrition(result);
}
export type Candidate = {
  mealId: string;
  code: string;
  mealType: string;
  portion: string;
  portionScale: number;
  nutrition: Nutrients;
  preferred: number;
  disliked: number;
  reasonCodes: string[];
};
export function chooseDay(
  groups: Candidate[][],
  target: Omit<Nutrients, 'weightGrams'>,
  history: string[][],
): Candidate[] {
  if (groups.some((group) => !group.length))
    throw new UnprocessableEntityException({
      code: 'NO_SAFE_MEAL_FOR_SLOT',
      message: 'No suitable meal is published for every required meal slot',
    });
  let best: Candidate[] | undefined;
  let bestScore: number[] | undefined;
  const repeatPenalty = new Map<string, number>();
  for (const candidate of groups.flat()) {
    const count = history
      .slice(-6)
      .filter((day) => day.includes(candidate.mealId)).length;
    repeatPenalty.set(
      candidate.mealId,
      (history.at(-1)?.includes(candidate.mealId) ? 2 : 0) +
        Math.max(0, count + 1 - 2),
    );
  }
  const score = (items: Candidate[]) => {
    let outside = 0,
      deviation = 0;
    for (const key of [
      'caloriesKcal',
      'proteinGrams',
      'fatGrams',
      'carbGrams',
    ] as const) {
      if (target[key] <= 0) continue;
      const actual =
        items[0].nutrition[key] +
        items[1].nutrition[key] +
        items[2].nutrition[key];
      const relative = Math.abs(actual - target[key]) / target[key];
      if (relative > 0.25) outside++;
      deviation += relative;
    }
    let repeats = 0;
    for (const item of items) repeats += repeatPenalty.get(item.mealId) ?? 0;
    return [
      outside,
      items.reduce((v, x) => v + x.disliked, 0),
      repeats,
      deviation,
      -items.reduce((v, x) => v + x.preferred, 0),
    ];
  };
  const smaller = (a: number[], b: number[]) => {
    for (let i = 0; i < a.length; i++) {
      if (Math.abs(a[i] - b[i]) < 1e-9) continue;
      return a[i] < b[i];
    }
    return false;
  };
  for (const a of groups[0])
    for (const b of groups[1])
      for (const c of groups[2]) {
        const items = [a, b, c],
          value = score(items);
        if (!bestScore || smaller(value, bestScore)) {
          best = items;
          bestScore = value;
        }
      }
  return best!.map((item) => ({
    ...item,
    reasonCodes: [
      ...item.reasonCodes,
      ...(item.disliked ? ['DISLIKED_INGREDIENT_CONFIRMATION_REQUIRED'] : []),
      ...(item.preferred ? ['PREFERRED_INGREDIENT'] : []),
      ...(bestScore![2] > 0 ? ['VARIETY_LIMITED'] : []),
      ...(bestScore![0] > 0 ? ['TARGET_RANGE_UNAVAILABLE'] : []),
    ],
  }));
}
