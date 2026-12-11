import { describe, expect, it, vi } from 'vitest';
import { OrderSafetyService } from './order-safety.service.js';

const mealId = 'meal-1';
const memberId = 'member-1';
const line = {
  mealType: 'BREAKFAST',
  mealSnapshot: { id: mealId },
  recipeSnapshot: {
    recipeVersion: 2,
    ingredients: [{ id: 'ingredient-1' }],
  },
  modificationSnapshot: {
    removedIngredientIds: [],
    addedIngredientIds: [],
    addonIds: [],
  },
  order: {
    memberId,
    serviceDate: new Date('2026-10-21T00:00:00.000Z'),
    participant: { guest: null },
    subscription: { household: { ownerUserId: 'owner-1' } },
  },
};

function setup(status = 'SAFE', recipeVersion = 2) {
  const db = {
    dailyOrderLine: { findUnique: vi.fn().mockResolvedValue(line) },
    memberMealSelection: {
      findUnique: vi.fn().mockResolvedValue({
        status,
        mealId,
        removedIngredientIds: [],
        addedIngredientIds: [],
        addonIds: [],
      }),
    },
    $executeRaw: vi.fn().mockResolvedValue(0),
  };
  const nutrition = {
    ownedMember: vi.fn().mockResolvedValue({ id: memberId }),
    evaluate: vi.fn().mockResolvedValue({
      safe: true,
      meal: {
        mealType: 'BREAKFAST',
        recipeVersion,
        ingredients: [{ ingredientId: 'ingredient-1', removable: false }],
      },
    }),
  };
  return {
    db,
    nutrition,
    safety: new OrderSafetyService(nutrition as never),
  };
}

describe('paid order safety gate', () => {
  it('stops a paid meal after the questionnaire invalidates its selection', async () => {
    const { db, nutrition, safety } = setup('CONFLICT');
    await expect(safety.assertOrderLine(db as never, 'line-1')).rejects.toThrow(
      'The ordered meal no longer matches an approved selection',
    );
    expect(nutrition.evaluate).not.toHaveBeenCalled();
  });

  it('stops packing when the approved recipe was changed', async () => {
    const { db, safety } = setup('SAFE', 3);
    await expect(safety.assertOrderLine(db as never, 'line-1')).rejects.toThrow(
      'The meal needs a new safety review before preparation',
    );
  });

  it('rejects a meal that no longer belongs to the ordered meal type', async () => {
    const { db, nutrition, safety } = setup();
    nutrition.evaluate.mockResolvedValueOnce({
      safe: true,
      meal: {
        mealType: 'LUNCH',
        recipeVersion: 2,
        ingredients: [{ ingredientId: 'ingredient-1', removable: false }],
      },
    });
    await expect(safety.assertOrderLine(db as never, 'line-1')).rejects.toThrow(
      'The meal needs a new safety review before preparation',
    );
  });

  it('allows a current safe selection with the same recipe', async () => {
    const { db, safety } = setup();
    await expect(
      safety.assertOrderLine(db as never, 'line-1'),
    ).resolves.toBeUndefined();
  });

  it('allows a guest only with an explicit empty allergy declaration', async () => {
    const { db, safety } = setup();
    db.dailyOrderLine.findUnique.mockResolvedValueOnce({
      ...line,
      order: {
        ...line.order,
        memberId: null,
        participant: { guest: { allergySnapshot: { allergenIds: [] } } },
      },
    });
    await expect(
      safety.assertOrderLine(db as never, 'guest-line'),
    ).resolves.toBeUndefined();
  });

  it('blocks a guest with declared allergies until reviewed', async () => {
    const { db, safety } = setup();
    db.dailyOrderLine.findUnique.mockResolvedValueOnce({
      ...line,
      order: {
        ...line.order,
        memberId: null,
        participant: {
          guest: { allergySnapshot: { allergenIds: ['allergen-1'] } },
        },
      },
    });
    await expect(
      safety.assertOrderLine(db as never, 'guest-line'),
    ).rejects.toThrow(
      'A guest needs an explicit no-allergy declaration or a verified plan',
    );
  });
});
