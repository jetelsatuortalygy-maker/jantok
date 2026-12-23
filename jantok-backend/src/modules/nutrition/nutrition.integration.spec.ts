import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { PrismaService } from '../../database/prisma.service.js';
import { CutoffService } from '../cutoff/cutoff.service.js';
import { NutritionService } from './nutrition.service.js';
import { seedPresentationFood } from './demo-food-seed.js';
import { MenuService } from '../menu/menu.service.js';

describe.skipIf(!process.env.NUTRITION_TEST_DATABASE_URL)(
  'nutrition with isolated PostgreSQL',
  () => {
    let db: PrismaService,
      service: NutritionService,
      userId: string,
      memberId: string,
      otherId: string,
      start: string;
    beforeAll(async () => {
      process.env.DATABASE_URL = process.env.NUTRITION_TEST_DATABASE_URL;
      process.env.APP_ENV = 'test';
      db = new PrismaService();
      await db.$connect();
      service = new NutritionService(db, new CutoffService(db));
      const activity = await db.activityLevel.upsert({
        where: { code: 'MEDIUM' },
        create: {
          code: 'MEDIUM',
          nameRu: 'Умеренная',
          nameKk: 'Орташа',
          nameEn: 'Moderate',
        },
        update: {},
      });
      await seedPresentationFood(db);
      await seedPresentationFood(db);
      const diet = await db.dietType.findUniqueOrThrow({
        where: { code: 'BALANCED' },
      });
      const milk = await db.allergen.findUniqueOrThrow({
        where: { code: 'MILK' },
      });
      const user = await db.user.create({
        data: {
          phone: '+77009991105',
          firstName: 'Nutrition',
          lastName: 'Test',
          household: { create: {} },
        },
        include: { household: true },
      });
      userId = user.id;
      const profile = {
        heightCm: 170,
        weightKg: 70,
        activityLevelId: activity.id,
        dietTypeId: diet.id,
        goal: 'MAINTAIN' as const,
        questionnaireCompletedAt: new Date(),
        allergyDeclarationStatus: 'DECLARED' as const,
      };
      const member = await db.householdMember.create({
        data: {
          householdId: user.household!.id,
          firstName: 'Milk restricted',
          birthDate: new Date('1990-01-01'),
          profile: { create: profile },
          allergies: { create: { allergenId: milk.id } },
        },
      });
      memberId = member.id;
      otherId = (
        await db.householdMember.create({
          data: {
            householdId: user.household!.id,
            firstName: 'No restrictions',
            birthDate: new Date('1990-01-01'),
            profile: {
              create: { ...profile, allergyDeclarationStatus: 'NONE' },
            },
          },
        })
      ).id;
      const coefficients = {
        base_kcal: 500,
        weight_kcal_per_kg: 10,
        height_kcal_per_cm: 4,
        age_kcal_per_year: 2,
        activity_multiplier_MEDIUM: 1,
        goal_multiplier_MAINTAIN: 1,
        sport_kcal_per_hour: 25,
        sport_intensity_NONE: 0,
        protein_ratio: 0.2,
        fat_ratio: 0.3,
        carb_ratio: 0.5,
      };
      await db.nutritionRuleSet.create({
        data: {
          version: 500,
          status: 'DEMO',
          ageGroup: 'AGE_18_PLUS',
          disclaimerRu: 'Демонстрация',
          disclaimerKk: 'Көрсетілім',
          disclaimerEn: 'Demonstration',
          coefficients: {
            create: Object.entries(coefficients).map(([key, value]) => ({
              key,
              value,
            })),
          },
        },
      });
      await db.cutoffPolicy.create({ data: { version: 500, status: 'DEMO' } });
      start = new Date(Date.now() + 2 * 86400000).toISOString().slice(0, 10);
    }, 60000);
    afterAll(async () => {
      await db?.$disconnect();
    });
    it('builds the same kind of plan for a visitor and stores nothing', async () => {
      const [activity, diet, milk] = await Promise.all([
        db.activityLevel.findUniqueOrThrow({ where: { code: 'MEDIUM' } }),
        db.dietType.findUniqueOrThrow({ where: { code: 'BALANCED' } }),
        db.allergen.findUniqueOrThrow({ where: { code: 'MILK' } }),
      ]);
      const before = [
        await db.householdMember.count(),
        await db.nutritionRecommendation.count(),
        await db.staffTask.count(),
      ];
      const plan = await service.previewForGuest({
        birthDate: '1990-01-01',
        biologicalSex: 'UNSPECIFIED',
        heightCm: 170,
        weightKg: 70,
        activityLevelId: activity.id,
        sportIntensity: 'NONE',
        sportHoursPerWeek: 0,
        goal: 'MAINTAIN',
        dietTypeId: diet.id,
        allergyDeclarationStatus: 'DECLARED',
        portionPreference: 'RECOMMENDED',
        sportTypeIds: [],
        allergies: [{ allergenId: milk.id }],
        preferences: [],
      });
      const days = plan.menuProposal as {
        meals: { mealId: string; mealType: string }[];
      }[];
      expect(days).toHaveLength(7);
      expect(days.every((day) => day.meals.length === 3)).toBe(true);
      const withMilk = await db.meal.count({
        where: {
          id: { in: days.flatMap((day) => day.meals.map((m) => m.mealId)) },
          ingredients: {
            some: {
              ingredient: { allergens: { some: { allergenId: milk.id } } },
            },
          },
        },
      });
      expect(withMilk).toBe(0);
      expect([
        await db.householdMember.count(),
        await db.nutritionRecommendation.count(),
        await db.staffTask.count(),
      ]).toEqual(before);
    });
    it('seeds 42 unique records and publishes a complete, repeatable per-person plan', async () => {
      expect(
        await db.meal.count({ where: { code: { startsWith: 'JTK_' } } }),
      ).toBe(30);
      expect(
        await db.addon.count({ where: { code: { startsWith: 'JTK_' } } }),
      ).toBe(12);
      const rec = await service.recommend(userId, memberId, start);
      const days = rec.menuProposal as unknown as {
        date: string;
        meals: {
          mealId: string;
          mealType: string;
          nutrition: { caloriesKcal: number };
        }[];
        totals: { caloriesKcal: number };
      }[];
      expect(days).toHaveLength(30);
      for (const day of days) {
        expect(new Set(day.meals.map((m) => m.mealType)).size).toBe(3);
        expect(day.totals.caloriesKcal).toBe(
          day.meals.reduce((sum, m) => sum + m.nutrition.caloriesKcal, 0),
        );
      }
      expect(await db.memberMealSelection.count({ where: { memberId } })).toBe(
        90,
      );
      const selected = await db.meal.findMany({
        where: {
          id: { in: days.flatMap((d) => d.meals.map((m) => m.mealId)) },
        },
        include: {
          ingredients: {
            include: {
              ingredient: {
                include: { allergens: { include: { allergen: true } } },
              },
            },
          },
        },
      });
      expect(
        selected.every((m) =>
          m.ingredients.every((i) =>
            i.ingredient.allergens.every((a) => a.allergen.code !== 'MILK'),
          ),
        ),
      ).toBe(true);
      expect((await service.recommend(userId, memberId, start)).id).toBe(
        rec.id,
      );
      const plan = await service.validatePlanForPurchase(
        userId,
        [memberId],
        start,
      );
      expect(plan.planRefs).toHaveLength(1);
      await service.validatePlanForPurchase(
        userId,
        [memberId],
        start,
        30,
        plan.planRefs,
      );
    }, 60000);
    it('serves selected menus and rejects a quote after the questionnaire changes', async () => {
      const refs = await service.validatePlanForPurchase(
        userId,
        [memberId],
        start,
      );
      const menu = await new MenuService(
        db,
        service,
        new CutoffService(db),
      ).weekly(userId, start);
      expect(menu.days).toHaveLength(7);
      expect(menu.days[0].selections).toHaveLength(3);
      await db.memberProfile.update({
        where: { memberId },
        data: { version: { increment: 1 }, weightKg: 72 },
      });
      await expect(
        service.validatePlanForPurchase(
          userId,
          [memberId],
          start,
          30,
          refs.planRefs,
        ),
      ).rejects.toThrow('Recalculate');
    }, 60000);
    it('rolls back the whole plan when persistence fails on a later slot', async () => {
      await db.$executeRawUnsafe(
        `CREATE FUNCTION nutrition_test_fail_slot() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.meal_type = 'DINNER' AND EXISTS (SELECT 1 FROM household_members WHERE id=NEW.member_id AND first_name='No restrictions') THEN RAISE EXCEPTION 'injected slot failure'; END IF; RETURN NEW; END $$`,
      );
      await db.$executeRawUnsafe(
        `CREATE TRIGGER nutrition_test_fail_slot BEFORE INSERT ON member_meal_selections FOR EACH ROW EXECUTE FUNCTION nutrition_test_fail_slot()`,
      );
      try {
        await expect(service.recommend(userId, otherId, start)).rejects.toThrow(
          'injected slot failure',
        );
        expect(
          await db.memberMealSelection.count({ where: { memberId: otherId } }),
        ).toBe(0);
        expect(
          await db.nutritionRecommendation.count({
            where: { memberId: otherId },
          }),
        ).toBe(0);
      } finally {
        await db.$executeRawUnsafe(
          'DROP TRIGGER nutrition_test_fail_slot ON member_meal_selections',
        );
        await db.$executeRawUnsafe('DROP FUNCTION nutrition_test_fail_slot()');
      }
    }, 60000);
    it('does not leave a partial plan when a day has no published dinner', async () => {
      const brokenStart = new Date(
        new Date(`${start}T00:00:00Z`).getTime() + 35 * 86400000,
      )
        .toISOString()
        .slice(0, 10);
      const publication = await db.menuPublication.findUniqueOrThrow({
        where: { serviceDate: new Date(`${brokenStart}T00:00:00Z`) },
      });
      await db.publishedMenuOption.deleteMany({
        where: { publicationId: publication.id, mealType: 'DINNER' },
      });
      await expect(
        service.recommend(userId, otherId, brokenStart),
      ).rejects.toThrow('required slot');
      expect(
        await db.memberMealSelection.count({ where: { memberId: otherId } }),
      ).toBe(0);
      expect(
        await db.nutritionRecommendation.count({
          where: { memberId: otherId },
        }),
      ).toBe(0);
    }, 60000);
    it('requires an explicit dislike confirmation and preserves it across reloads and repeated confirmation', async () => {
      const ingredients = await db.ingredient.findMany({
        where: { code: { startsWith: 'JTK_' } },
      });
      await db.memberFoodPreference.createMany({
        data: ingredients.map((ingredient) => ({
          memberId: otherId,
          ingredientId: ingredient.id,
          kind: 'DISLIKED' as const,
        })),
      });
      await db.memberProfile.update({
        where: { memberId: otherId },
        data: { version: { increment: 1 } },
      });
      const recommendation = await service.recommend(userId, otherId, start);
      expect(recommendation.inputSnapshot).toMatchObject({
        requiresPreferenceConfirmation: true,
      });
      await expect(
        service.validatePlanForPurchase(userId, [otherId], start),
      ).rejects.toThrow('Confirm the proposed meals');
      await service.confirmRecommendation(userId, otherId, recommendation.id);
      const confirmed = await service.recommend(userId, otherId, start);
      expect(confirmed.id).toBe(recommendation.id);
      expect(confirmed.inputSnapshot).toMatchObject({
        preferenceConfirmed: true,
      });
      const refs = await service.validatePlanForPurchase(
        userId,
        [otherId],
        start,
      );
      await service.confirmRecommendation(userId, otherId, recommendation.id);
      await expect(
        service.validatePlanForPurchase(
          userId,
          [otherId],
          start,
          30,
          refs.planRefs,
        ),
      ).resolves.toEqual(refs);
    }, 60000);
  },
);
