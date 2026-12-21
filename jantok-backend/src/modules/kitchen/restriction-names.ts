type Names = {
  allergens: Map<string, string>;
  ingredients: Map<string, string>;
};

const list = (value: unknown): string[] =>
  Array.isArray(value)
    ? value.filter((item) => item !== null && item !== undefined).map(String)
    : [];

/** Unknown codes and ids are kept as they are: a restriction is never dropped. */
export function restrictionNames(snapshot: unknown, names: Names) {
  const source = (snapshot ?? {}) as Record<string, unknown>;
  const guest = Object.values(
    (source.guestAllergies ?? {}) as Record<string, unknown>,
  )
    .flat()
    .filter((value) => value !== null && value !== '' && value !== false)
    .map((value) =>
      typeof value === 'object' ? JSON.stringify(value) : String(value),
    );
  const allergens = [...list(source.memberAllergens), ...guest];
  return {
    allergens: allergens.map((code) => names.allergens.get(code) ?? code),
    removed: list(source.removedIngredientIds).map(
      (id) => names.ingredients.get(id) ?? id,
    ),
    added: list(source.addedIngredientIds).map(
      (id) => names.ingredients.get(id) ?? id,
    ),
  };
}
