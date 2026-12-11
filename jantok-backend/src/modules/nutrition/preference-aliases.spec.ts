import { describe, expect, it } from 'vitest';
import { normalizeFoodPreferences } from './preference-aliases.js';

describe('old demo ingredient preferences', () => {
  const ingredients = [
    { id: 'old-milk', code: 'MILK', verified: true },
    { id: 'milk', code: 'JTK_MILK', verified: true },
    { id: 'old-oats', code: 'OATS', verified: true },
    { id: 'oats', code: 'JTK_OATS', verified: true },
  ];
  it('applies saved legacy likes and dislikes to ingredients in current recipes without changing the input', () => {
    const saved = [
      { ingredientId: 'old-milk', kind: 'DISLIKED' },
      { ingredientId: 'old-oats', kind: 'PREFERRED' },
      { ingredientId: 'custom-ingredient', kind: 'PREFERRED' },
    ];
    expect(normalizeFoodPreferences(saved, ingredients)).toEqual([
      { ingredientId: 'milk', kind: 'DISLIKED' },
      { ingredientId: 'oats', kind: 'PREFERRED' },
      { ingredientId: 'custom-ingredient', kind: 'PREFERRED' },
    ]);
    expect(saved[0].ingredientId).toBe('old-milk');
  });
  it('keeps a dislike when old and new preference IDs disagree', () => {
    for (const saved of [
      [
        { ingredientId: 'old-milk', kind: 'DISLIKED' },
        { ingredientId: 'milk', kind: 'PREFERRED' },
      ],
      [
        { ingredientId: 'milk', kind: 'PREFERRED' },
        { ingredientId: 'old-milk', kind: 'DISLIKED' },
      ],
    ])
      expect(normalizeFoodPreferences(saved, ingredients)).toEqual([
        { ingredientId: 'milk', kind: 'DISLIKED' },
      ]);
  });
  it('does not guess an alias without a verified equivalent in the catalog', () => {
    const saved = [{ ingredientId: 'old-milk', kind: 'DISLIKED' }];
    expect(
      normalizeFoodPreferences(
        saved,
        ingredients.map((item) => ({ ...item, verified: false })),
      ),
    ).toEqual(saved);
  });
});
