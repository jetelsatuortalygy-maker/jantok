import { describe, expect, it } from 'vitest';
import { restrictionNames } from './restriction-names.js';

const names = {
  allergens: new Map([['MILK', 'Молоко']]),
  ingredients: new Map([['i1', 'Лук']]),
};

describe('restrictionNames', () => {
  it('translates known codes and keeps unknown ones visible', () => {
    expect(
      restrictionNames(
        {
          memberAllergens: ['MILK', 'киви'],
          guestAllergies: { codes: ['MILK'], note: 'мёд' },
          removedIngredientIds: ['i1', 'missing'],
          addedIngredientIds: [],
        },
        names,
      ),
    ).toEqual({
      allergens: ['Молоко', 'киви', 'Молоко', 'мёд'],
      removed: ['Лук', 'missing'],
      added: [],
    });
  });

  it('handles add-on lines without restrictions', () => {
    expect(restrictionNames({}, names)).toEqual({
      allergens: [],
      removed: [],
      added: [],
    });
  });
});
