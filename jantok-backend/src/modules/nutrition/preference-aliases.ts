/** Keep the old demo preference IDs usable with the current recipe catalog. */
export function normalizeFoodPreferences<
  T extends { ingredientId: string; kind: string },
>(
  preferences: T[],
  ingredients: { id: string; code: string; verified: boolean }[],
): T[] {
  const aliases = new Map<string, string>();
  for (const code of ['MILK', 'OATS']) {
    const legacy = ingredients.find((item) => item.code === code);
    const current = ingredients.find(
      (item) => item.code === `JTK_${code}` && item.verified,
    );
    if (legacy && current) aliases.set(legacy.id, current.id);
  }
  const canonical = new Map<string, T>();
  for (const preference of preferences) {
    const ingredientId =
      aliases.get(preference.ingredientId) ?? preference.ingredientId;
    const previous = canonical.get(ingredientId);
    if (!previous || preference.kind === 'DISLIKED')
      canonical.set(ingredientId, { ...preference, ingredientId });
  }
  return [...canonical.values()];
}
