import { describe, expect, it, vi } from 'vitest';
import { HouseholdService } from './household.service.js';
const ingredients = [
  { id: 'legacy-milk', code: 'MILK', verified: true },
  { id: 'legacy-oats', code: 'OATS', verified: true },
  { id: 'milk', code: 'JTK_MILK', verified: true },
  { id: 'oats', code: 'JTK_OATS', verified: true },
  { id: 'rice', code: 'JTK_RICE', verified: true },
];
function fixture(items = ingredients) {
  const preferences = [{ ingredientId: 'legacy-milk', kind: 'DISLIKED' }];
  const db = {
    activityLevel: { findMany: vi.fn(async () => []) },
    sportType: { findMany: vi.fn(async () => []) },
    dietType: { findMany: vi.fn(async () => []) },
    allergen: {
      findMany: vi.fn(async () => [{ id: 'allergen-milk', code: 'MILK' }]),
    },
    ingredient: { findMany: vi.fn(async () => items) },
    household: {
      findUniqueOrThrow: vi.fn(async () => ({
        members: [{ id: 'member', foodPreferences: preferences }],
      })),
    },
  };
  return {
    service: new HouseholdService(db as never, {} as never, {} as never),
    preferences,
    db,
  };
}
describe('questionnaire catalog recipe identity', () => {
  it('offers canonical recipe products once while retaining the milk allergen', async () => {
    const { service } = fixture();
    const result = await service.catalogs();
    expect(result.ingredients.map((item) => item.id)).toEqual([
      'milk',
      'oats',
      'rice',
    ]);
    expect(result.allergens).toEqual([{ id: 'allergen-milk', code: 'MILK' }]);
  });
  it('keeps older ingredients available when there is no current recipe equivalent', async () => {
    const { service } = fixture(ingredients.slice(0, 2));
    expect(
      (await service.catalogs()).ingredients.map((item) => item.id),
    ).toEqual(['legacy-milk', 'legacy-oats']);
  });
  it('restores saved legacy dislikes with the canonical id without changing historical rows', async () => {
    const { service, preferences } = fixture();
    const result = await service.get('owner');
    expect(result.members[0].foodPreferences).toEqual([
      { ingredientId: 'milk', kind: 'DISLIKED' },
    ]);
    expect(preferences).toEqual([
      { ingredientId: 'legacy-milk', kind: 'DISLIKED' },
    ]);
  });
});
