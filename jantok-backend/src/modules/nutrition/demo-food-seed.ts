import { MealType } from '@prisma/client';
import type { PrismaService } from '../../database/prisma.service.js';
import {
  DEMO_ALLERGENS,
  DEMO_EXTRAS,
  DEMO_FOOD_VERSION,
  DEMO_INGREDIENTS,
  DEMO_MEALS,
  type DemoRecipe,
} from './demo-food-data.js';

export const normalizeCatalogText = (value: string) =>
  value.normalize('NFKC').trim().toLocaleLowerCase().replace(/\s+/g, ' ');
export function demoRecipeNutrition(recipe: DemoRecipe) {
  const totals = {
    weightGrams: recipe.grams,
    caloriesKcal: 0,
    proteinGrams: 0,
    fatGrams: 0,
    carbGrams: 0,
  };
  for (const [code, grams] of Object.entries(recipe.parts)) {
    const ingredient = DEMO_INGREDIENTS.find((i) => i[0] === code);
    if (!ingredient) throw new Error(`Unknown demo ingredient ${code}`);
    totals.caloriesKcal += (grams * ingredient[4]) / 100;
    totals.proteinGrams += (grams * ingredient[5]) / 100;
    totals.fatGrams += (grams * ingredient[6]) / 100;
    totals.carbGrams += (grams * ingredient[7]) / 100;
  }
  return Object.fromEntries(
    Object.entries(totals).map(([key, value]) => [
      key,
      Math.round(value * 100) / 100,
    ]),
  ) as typeof totals;
}
export async function seedPresentationFood(prisma: PrismaService) {
  if (process.env.APP_ENV === 'production')
    throw new Error('Presentation food cannot be seeded in production');
  const origin = (
    process.env.PUBLIC_BASE_URL || 'https://37.27.144.248'
  ).replace(/\/$/, '');
  const allergens = new Map<string, string>();
  for (const [code, nameRu, nameKk, nameEn, aliases] of DEMO_ALLERGENS) {
    const row = await prisma.allergen.upsert({
      where: { code },
      create: { code, nameRu, nameKk, nameEn },
      update: { nameRu, nameKk, nameEn },
    });
    allergens.set(code, row.id);
    for (const [locale, value] of [
      ['ru', nameRu],
      ['kk', nameKk],
      ['en', nameEn],
      ...aliases.map((value) => ['und', value]),
    ]) {
      const normalized = normalizeCatalogText(value);
      await prisma.catalogAlias.upsert({
        where: {
          kind_targetCode_locale_normalized: {
            kind: 'ALLERGEN',
            targetCode: code,
            locale,
            normalized,
          },
        },
        create: {
          kind: 'ALLERGEN',
          targetCode: code,
          locale,
          value,
          normalized,
          verified: true,
          source: DEMO_FOOD_VERSION,
        },
        update: { verified: true },
      });
    }
  }
  const tags = new Map<string, string>();
  for (const code of ['MEAT', 'FISH', 'DAIRY', 'EGG']) {
    const t = await prisma.ingredientTag.upsert({
      where: { code },
      create: { code },
      update: {},
    });
    tags.set(code, t.id);
  }
  const ingredients = new Map<string, string>();
  for (const [
    key,
    nameRu,
    nameKk,
    nameEn,
    caloriesPer100g,
    proteinPer100g,
    fatPer100g,
    carbPer100g,
    risks = [],
  ] of DEMO_INGREDIENTS) {
    const code = `JTK_${key}`;
    const data = {
      nameRu,
      nameKk,
      nameEn,
      verified: true,
      isHalal: true,
      caloriesPer100g,
      proteinPer100g,
      fatPer100g,
      carbPer100g,
      inventoryDimension: 'MASS' as const,
      inventoryUnit: 'g',
      densityGramsPerMl: 1,
    };
    const row = await prisma.ingredient.upsert({
      where: { code },
      create: { code, ...data },
      update: data,
    });
    ingredients.set(key, row.id);
    for (const risk of risks)
      await prisma.ingredientAllergen.upsert({
        where: {
          ingredientId_allergenId: {
            ingredientId: row.id,
            allergenId: allergens.get(risk)!,
          },
        },
        create: { ingredientId: row.id, allergenId: allergens.get(risk)! },
        update: {},
      });
    const ingredientTags = [
      ...(['BEEF', 'TURKEY', 'CHICKEN'].includes(key) ? ['MEAT'] : []),
      ...(risks.includes('FISH') ? ['FISH'] : []),
      ...(risks.includes('MILK') ? ['DAIRY'] : []),
      ...(risks.includes('EGG') ? ['EGG'] : []),
    ];
    for (const tag of ingredientTags)
      await prisma.ingredientTagLink.upsert({
        where: {
          ingredientId_tagId: { ingredientId: row.id, tagId: tags.get(tag)! },
        },
        create: { ingredientId: row.id, tagId: tags.get(tag)! },
        update: {},
      });
    for (const [locale, value] of [
      ['ru', nameRu],
      ['kk', nameKk],
      ['en', nameEn],
    ]) {
      const normalized = normalizeCatalogText(value);
      await prisma.catalogAlias.upsert({
        where: {
          kind_targetCode_locale_normalized: {
            kind: 'INGREDIENT',
            targetCode: code,
            locale,
            normalized,
          },
        },
        create: {
          kind: 'INGREDIENT',
          targetCode: code,
          locale,
          value,
          normalized,
          verified: true,
          source: DEMO_FOOD_VERSION,
        },
        update: { verified: true },
      });
    }
  }
  for (const [code, nameRu, nameKk, nameEn, excluded] of [
    ['BALANCED', 'Сбалансированное', 'Теңгерімді', 'Balanced', []],
    [
      'VEGETARIAN',
      'Вегетарианское',
      'Вегетариандық',
      'Vegetarian',
      ['MEAT', 'FISH'],
    ],
    [
      'VEGAN',
      'Растительное',
      'Өсімдік негізіндегі',
      'Plant based',
      ['MEAT', 'FISH', 'DAIRY', 'EGG'],
    ],
  ] as const) {
    const diet = await prisma.dietType.upsert({
      where: { code },
      create: { code, nameRu, nameKk, nameEn },
      update: { nameRu, nameKk, nameEn },
    });
    for (const tag of excluded)
      await prisma.dietTypeExcludedTag.upsert({
        where: {
          dietTypeId_tagId: { dietTypeId: diet.id, tagId: tags.get(tag)! },
        },
        create: { dietTypeId: diet.id, tagId: tags.get(tag)! },
        update: {},
      });
  }
  for (const [code, nameRu, nameKk, nameEn] of [
    ['LOW', 'Невысокая', 'Төмен', 'Low'],
    ['MEDIUM', 'Умеренная', 'Орташа', 'Moderate'],
    ['HIGH', 'Высокая', 'Жоғары', 'High'],
  ])
    await prisma.activityLevel.updateMany({
      where: { code },
      data: { nameRu, nameKk, nameEn },
    });
  for (const [code, nameRu, nameKk, nameEn] of [
    ['WALKING', 'Ходьба', 'Жаяу жүру', 'Walking'],
    ['RUNNING', 'Бег', 'Жүгіру', 'Running'],
    ['FITNESS', 'Фитнес', 'Фитнес', 'Fitness'],
    ['SWIMMING', 'Плавание', 'Жүзу', 'Swimming'],
  ])
    await prisma.sportType.upsert({
      where: { code },
      create: { code, nameRu, nameKk, nameEn },
      update: { nameRu, nameKk, nameEn },
    });
  const meals = [];
  for (const r of DEMO_MEALS) {
    const n = demoRecipeNutrition(r);
    const type =
      r.code[4] === 'B'
        ? MealType.BREAKFAST
        : r.code[4] === 'L'
          ? MealType.LUNCH
          : MealType.DINNER;
    const data = {
      mealType: type,
      compositionVerified: true,
      isHalal: true,
      active: true,
      caloriesKcal: Math.round(n.caloriesKcal),
      proteinGrams: n.proteinGrams,
      fatGrams: n.fatGrams,
      carbGrams: n.carbGrams,
      servingWeightGrams: r.grams,
      photoUrl: `${origin}/media/food/${r.code}.webp`,
      yieldFactor: 1,
      lossFactor: 0,
    };
    const row = await prisma.meal.upsert({
      where: { code: r.code },
      create: { code: r.code, ...data },
      update: data,
    });
    meals.push(row);
    for (const [i, locale] of ['ru', 'kk', 'en'].entries())
      await prisma.mealTranslation.upsert({
        where: { mealId_locale: { mealId: row.id, locale } },
        create: {
          mealId: row.id,
          locale,
          name: r.names[i],
          description: r.descriptions[i],
        },
        update: { name: r.names[i], description: r.descriptions[i] },
      });
    for (const [key, amount] of Object.entries(r.parts))
      await prisma.mealIngredient.upsert({
        where: {
          mealId_ingredientId: {
            mealId: row.id,
            ingredientId: ingredients.get(key)!,
          },
        },
        create: {
          mealId: row.id,
          ingredientId: ingredients.get(key)!,
          amount,
          unit: 'g',
        },
        update: { amount, unit: 'g' },
      });
  }
  const category = await prisma.addonCategory.upsert({
    where: { code: 'JTK_EXTRAS' },
    create: {
      code: 'JTK_EXTRAS',
      nameRu: 'К вашему рациону',
      nameKk: 'Рационыңызға қосымша',
      nameEn: 'Add to your plan',
    },
    update: {},
  });
  for (const r of DEMO_EXTRAS) {
    const composition = (i: number) =>
      Object.keys(r.parts)
        .map((key) => DEMO_INGREDIENTS.find((x) => x[0] === key)![i + 1])
        .join(', ');
    const data = {
      nameRu: r.names[0],
      nameKk: r.names[1],
      nameEn: r.names[2],
      descriptionRu: r.descriptions[0],
      descriptionKk: r.descriptions[1],
      descriptionEn: r.descriptions[2],
      compositionRu: composition(0),
      compositionKk: composition(1),
      compositionEn: composition(2),
      verified: true,
      isHalal: true,
      active: true,
      priceKzt: r.price!,
      unit: r.unit!,
      categoryId: category.id,
      photoUrl: `${origin}/media/food/${r.code}.webp`,
    };
    const row = await prisma.addon.upsert({
      where: { code: r.code },
      create: { code: r.code, ...data, stockUnits: 1000 },
      update: data,
    });
    for (const [key, amount] of Object.entries(r.parts))
      await prisma.addonIngredient.upsert({
        where: {
          addonId_ingredientId: {
            addonId: row.id,
            ingredientId: ingredients.get(key)!,
          },
        },
        create: {
          addonId: row.id,
          ingredientId: ingredients.get(key)!,
          amount,
          unit: 'g',
        },
        update: { amount, unit: 'g' },
      });
  }
  const localDate = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Almaty',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
  for (let day = 0; day < 90; day++) {
    const serviceDate = new Date(
      new Date(`${localDate}T00:00:00Z`).getTime() + day * 86400000,
    );
    const cycle = Math.floor(serviceDate.getTime() / 86400000);
    const pub = await prisma.menuPublication.upsert({
      where: { serviceDate },
      create: { serviceDate, status: 'PUBLISHED', publishedAt: new Date() },
      update: {},
    });
    for (const m of meals) {
      const index = Number(m.code.slice(-2)) - 1;
      if (index === cycle % 10 || index === (cycle + 4) % 10) continue;
      await prisma.publishedMenuOption.upsert({
        where: {
          publicationId_mealType_mealId: {
            publicationId: pub.id,
            mealType: m.mealType,
            mealId: m.id,
          },
        },
        create: {
          publicationId: pub.id,
          mealId: m.id,
          mealType: m.mealType,
          recommended: index === (cycle + 1) % 10,
          sortOrder: (index - (cycle % 10) + 10) % 10,
        },
        update: {},
      });
    }
  }
}
