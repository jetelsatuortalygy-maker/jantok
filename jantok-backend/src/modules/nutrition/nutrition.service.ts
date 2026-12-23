import {
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import {
  AgeGroup,
  NutritionRuleStatus,
  type MemberMealSelection,
  type Prisma,
} from '@prisma/client';
import { createHash } from 'node:crypto';
import { PrismaService } from '../../database/prisma.service.js';
import type {
  GuestPlanDto,
  MealReviewDto,
  SelectMealDto,
} from './nutrition.dto.js';
import { CutoffService } from '../cutoff/cutoff.service.js';
import {
  amountGrams,
  chooseDay,
  PLAN_POLICY_VERSION,
  PORTIONS,
  recipeNutrition,
  sumNutrition,
  type Candidate,
  type Nutrients,
} from './plan-engine.js';
import { normalizeCatalogText } from './demo-food-seed.js';
import { normalizeFoodPreferences } from './preference-aliases.js';

const json = (value: unknown) =>
  JSON.parse(JSON.stringify(value)) as Prisma.InputJsonValue;
const mapValue = (value: unknown): Record<string, unknown> =>
  value && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
const digest = (value: unknown) =>
  createHash('sha256').update(JSON.stringify(value)).digest('hex');
export type PlanRef = {
  memberId: string;
  recommendationId: string;
  profileVersion: number;
  checksum: string;
};
type PlanMember = Awaited<ReturnType<NutritionService['ownedMember']>>;
/** A visitor sees one week; the full 30 days are built after registration. */
const GUEST_PLAN_DAYS = 7;
const almatyDate = (value: Date) =>
  new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Almaty',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(value);
type HydrationCache = {
  members: Map<string, Awaited<ReturnType<NutritionService['ownedMember']>>>;
  checks: Map<string, Awaited<ReturnType<NutritionService['evaluate']>>>;
};

export function ageAt(birthDate: Date, serviceDate: Date) {
  let age = serviceDate.getUTCFullYear() - birthDate.getUTCFullYear();
  if (
    serviceDate.getUTCMonth() < birthDate.getUTCMonth() ||
    (serviceDate.getUTCMonth() === birthDate.getUTCMonth() &&
      serviceDate.getUTCDate() < birthDate.getUTCDate())
  )
    age--;
  return age;
}
export function ageGroupAt(birthDate: Date, serviceDate: Date): AgeGroup {
  const age = ageAt(birthDate, serviceDate);
  if (age < 0) throw new Error('Birth date is after service date');
  return age <= 5
    ? AgeGroup.AGE_0_5
    : age <= 12
      ? AgeGroup.AGE_6_12
      : age <= 17
        ? AgeGroup.AGE_13_17
        : AgeGroup.AGE_18_PLUS;
}

export function calculateNutrition(
  coefficients: Record<string, number>,
  input: {
    weightKg: number;
    heightCm: number;
    age: number;
    activityCode: string;
    goal: string;
    sportHoursPerWeek: number;
    sportIntensity: string;
  },
  ruleVersion: number,
) {
  const activityKey = `activity_multiplier_${input.activityCode}`;
  const goalKey = `goal_multiplier_${input.goal}`;
  const intensityKey = `sport_intensity_${input.sportIntensity}`;
  const required = [
    'base_kcal',
    'weight_kcal_per_kg',
    'height_kcal_per_cm',
    'age_kcal_per_year',
    activityKey,
    goalKey,
    'sport_kcal_per_hour',
    intensityKey,
    'protein_ratio',
    'fat_ratio',
    'carb_ratio',
  ];
  for (const key of required)
    if (coefficients[key] == null)
      throw new Error(`Rule set ${ruleVersion} misses coefficient ${key}`);
  if (
    Math.abs(
      coefficients.protein_ratio +
        coefficients.fat_ratio +
        coefficients.carb_ratio -
        1,
    ) > 0.000001
  )
    throw new Error(`Rule set ${ruleVersion} macro ratios must total 1`);
  const base =
    coefficients.base_kcal +
    input.weightKg * coefficients.weight_kcal_per_kg +
    input.heightCm * coefficients.height_kcal_per_cm -
    input.age * coefficients.age_kcal_per_year;
  const caloriesKcal = Math.max(
    1,
    Math.round(
      base * coefficients[activityKey] * coefficients[goalKey] +
        input.sportHoursPerWeek *
          coefficients.sport_kcal_per_hour *
          coefficients[intensityKey],
    ),
  );
  const twoDecimals = (value: number) => Math.round(value * 100) / 100;
  return {
    caloriesKcal,
    proteinGrams: twoDecimals((caloriesKcal * coefficients.protein_ratio) / 4),
    fatGrams: twoDecimals((caloriesKcal * coefficients.fat_ratio) / 9),
    carbGrams: twoDecimals((caloriesKcal * coefficients.carb_ratio) / 4),
  };
}

@Injectable()
export class NutritionService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly cutoffs: CutoffService,
  ) {}
  async ownedMember(
    userId: string,
    memberId: string,
    db: Prisma.TransactionClient = this.prisma,
  ) {
    const member = await db.householdMember.findFirst({
      where: {
        id: memberId,
        deletedAt: null,
        household: { ownerUserId: userId },
      },
      include: {
        profile: {
          include: {
            activityLevel: true,
            dietType: { include: { excludedTags: true } },
          },
        },
        allergies: true,
        foodPreferences: true,
        sports: true,
      },
    });
    if (!member)
      throw new NotFoundException({
        code: 'MEMBER_NOT_FOUND',
        message: 'Member not found',
      });
    if (member.foodPreferences.length) {
      const aliases = await db.ingredient.findMany({
        where: { code: { in: ['MILK', 'OATS', 'JTK_MILK', 'JTK_OATS'] } },
        select: { id: true, code: true, verified: true },
      });
      member.foodPreferences = normalizeFoodPreferences(
        member.foodPreferences,
        aliases,
      );
    }
    return member;
  }
  private date(raw: string) {
    return new Date(`${raw}T00:00:00.000Z`);
  }
  async evaluate(
    member: Awaited<ReturnType<NutritionService['ownedMember']>>,
    mealId: string,
    removed: string[],
    added: string[],
    addons: string[],
    db: Prisma.TransactionClient = this.prisma,
  ) {
    const meal = await db.meal.findUnique({
      where: { id: mealId },
      include: {
        translations: true,
        ingredients: {
          include: { ingredient: { include: { allergens: true, tags: true } } },
        },
        allergenRisks: true,
      },
    });
    if (!meal?.active)
      throw new NotFoundException({
        code: 'MEAL_NOT_FOUND',
        message: 'Meal not found',
      });
    const reasons: string[] = [];
    if (
      !member.profile?.questionnaireCompletedAt ||
      member.profile.allergyDeclarationStatus === 'NOT_ANSWERED'
    )
      reasons.push('QUESTIONNAIRE_INCOMPLETE');
    if (!meal.isHalal || !meal.compositionVerified)
      reasons.push('MEAL_NOT_VERIFIED_HALAL');
    if (member.allergies.some((a) => a.requiresReview || a.freeText))
      reasons.push('UNCLASSIFIED_ALLERGY_REQUIRES_REVIEW');
    const allergyIds = new Set(
      member.allergies.flatMap((a) => (a.allergenId ? [a.allergenId] : [])),
    );
    for (const risk of meal.allergenRisks)
      if (allergyIds.has(risk.allergenId))
        reasons.push(`MEAL_ALLERGEN_${risk.riskType}:${risk.allergenId}`);
    const removedSet = new Set(removed);
    const ingredients = meal.ingredients.filter(
      (item) => !(removedSet.has(item.ingredientId) && item.removable),
    );
    const invalidRemoval = removed.filter(
      (id) =>
        !meal.ingredients.some(
          (item) => item.ingredientId === id && item.removable,
        ),
    );
    if (invalidRemoval.length)
      reasons.push('NON_REMOVABLE_OR_UNKNOWN_INGREDIENT');
    const extra = await db.ingredient.findMany({
      where: {
        id: { in: added },
        allowedAdditions: {
          some: { mealId, active: true, stockUnits: { gt: 0 } },
        },
      },
      include: { allergens: true, tags: true },
    });
    if (extra.length !== added.length)
      reasons.push('ADDITION_NOT_ALLOWED_OR_OUT_OF_STOCK');
    const addonRows = await db.addon.findMany({
      where: { id: { in: addons }, active: true },
      include: {
        ingredients: {
          include: { ingredient: { include: { allergens: true, tags: true } } },
        },
      },
    });
    if (addonRows.length !== addons.length) reasons.push('UNKNOWN_ADDON');
    if (addonRows.some((x) => !x.isHalal || !x.verified))
      reasons.push('ADDON_NOT_VERIFIED_HALAL');
    const allIngredients = [
      ...ingredients.map((x) => x.ingredient),
      ...extra,
      ...addonRows.flatMap((x) => x.ingredients.map((y) => y.ingredient)),
    ];
    const excludedTags = new Set(
      member.profile?.dietType?.excludedTags.map((x) => x.tagId) ?? [],
    );
    for (const ingredient of allIngredients) {
      if (!ingredient.isHalal || !ingredient.verified)
        reasons.push(`INGREDIENT_NOT_VERIFIED:${ingredient.id}`);
      if (ingredient.allergens.some((x) => allergyIds.has(x.allergenId)))
        reasons.push(`INGREDIENT_ALLERGEN:${ingredient.id}`);
      if (ingredient.tags.some((x) => excludedTags.has(x.tagId)))
        reasons.push(`DIET_EXCLUDED:${ingredient.id}`);
    }
    return { safe: reasons.length === 0, reasons: [...new Set(reasons)], meal };
  }
  async recommend(userId: string, memberId: string, rawDate: string) {
    const member = await this.ownedMember(userId, memberId);
    const date = this.date(rawDate);
    const priorSelections = await this.prisma.memberMealSelection.findMany({
      where: {
        memberId,
        serviceDate: {
          gte: date,
          lt: new Date(date.getTime() + 30 * 86400000),
        },
      },
    });
    const {
      birthDate,
      profile,
      profileVersion,
      group,
      rules,
      nutrition,
      allowed,
      blocked,
      proposal,
      chosen,
    } = await this.computePlan(member, rawDate, priorSelections, {
      days: 30,
      reportNoSafeMeal: true,
    });
    const checksum = digest({
      profileVersion,
      ruleVersion: rules.version,
      policy: PLAN_POLICY_VERSION,
      proposal,
    });
    const last = await this.prisma.nutritionRecommendation.findFirst({
      where: { memberId, serviceStartDate: date },
      orderBy: { createdAt: 'desc' },
    });
    if (last && mapValue(last.inputSnapshot).checksum === checksum) return last;
    return this.prisma.$transaction(
      async (tx) => {
        await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${memberId}`}))`;
        const current = await tx.memberProfile.findUniqueOrThrow({
          where: { memberId },
        });
        if (current.version !== profileVersion)
          throw new UnprocessableEntityException({
            code: 'PROFILE_CHANGED',
            message: 'Questionnaire changed during planning',
          });
        const recommendation = await tx.nutritionRecommendation.create({
          data: {
            memberId,
            ruleSetId: rules.id,
            serviceStartDate: date,
            ageGroupSnapshot: group,
            inputSnapshot: {
              weightKg: Number(profile.weightKg),
              heightCm: Number(profile.heightCm),
              age: ageAt(birthDate, date),
              activityCode: profile.activityLevel!.code,
              sportIntensity: profile.sportIntensity,
              sportHoursPerWeek: Number(profile.sportHoursPerWeek),
              goal: profile.goal,
              ruleVersion: rules.version,
              profileVersion,
              policyVersion: PLAN_POLICY_VERSION,
              checksum,
              requiresPreferenceConfirmation: chosen.some((s) =>
                s.reasonCodes.includes(
                  'DISLIKED_INGREDIENT_CONFIRMATION_REQUIRED',
                ),
              ),
            },
            caloriesKcal: nutrition.caloriesKcal,
            proteinGrams: nutrition.proteinGrams,
            fatGrams: nutrition.fatGrams,
            carbGrams: nutrition.carbGrams,
            recommendedPortion: profile.portionPreference,
            allowedMealIds: allowed,
            blockedMeals: blocked,
            menuProposal: json(proposal),
          },
        });
        for (const slot of chosen) {
          const old = priorSelections.find(
            (s) =>
              s.serviceDate.getTime() === slot.serviceDate.getTime() &&
              s.mealType === slot.mealType,
          );
          const data = {
            mealId: slot.mealId,
            menuOptionId: slot.menuOptionId,
            removedIngredientIds: slot.removedIngredientIds,
            addedIngredientIds: slot.addedIngredientIds,
            addonIds: slot.addonIds,
            status: 'SAFE' as const,
            recipeSnapshot: slot.recipeSnapshot,
            nutritionSnapshot: json(slot.nutritionSnapshot),
            priceSnapshot:
              slot.source === 'MANUAL'
                ? json(old?.priceSnapshot)
                : {
                    currency: 'KZT',
                    mealReplacementKzt: 0,
                    additionPriceKzt: 0,
                    addonPriceKzt: 0,
                    totalKzt: 0,
                  },
            safetySnapshot: {
              checkedAt: new Date().toISOString(),
              planId: recommendation.id,
              profileVersion,
              checksum,
              source: slot.source,
              reasonCodes: slot.reasonCodes,
              preferenceConfirmed: !slot.reasonCodes.includes(
                'DISLIKED_INGREDIENT_CONFIRMATION_REQUIRED',
              ),
            },
          };
          await tx.memberMealSelection.upsert({
            where: {
              memberId_serviceDate_mealType: {
                memberId,
                serviceDate: slot.serviceDate,
                mealType: slot.mealType,
              },
            },
            create: {
              memberId,
              serviceDate: slot.serviceDate,
              mealType: slot.mealType,
              ...data,
            },
            update: { ...data, version: { increment: 1 } },
          });
        }
        const incomplete = await tx.memberProfile.count({
          where: {
            member: { householdId: member.householdId, deletedAt: null },
            questionnaireCompletedAt: null,
          },
        });
        await tx.household.update({
          where: { id: member.householdId },
          data: {
            onboardingStep: incomplete ? 'MEMBERS' : 'COMPLETED',
            onboardingCompletedAt: incomplete ? null : new Date(),
            version: { increment: 1 },
          },
        });
        return recommendation;
      },
      { timeout: 30000 },
    );
  }
  /**
   * Personal plan for one person: allergens and diet are hard filters, then
   * every day is chosen by calories, macros and variety. Nothing is stored.
   */
  private async computePlan(
    member: PlanMember,
    rawDate: string,
    priorSelections: MemberMealSelection[],
    options: { days: number; reportNoSafeMeal: boolean },
  ) {
    const date = this.date(rawDate);
    if (!member.birthDate || !member.profile?.questionnaireCompletedAt)
      throw new UnprocessableEntityException({
        code: 'QUESTIONNAIRE_INCOMPLETE',
        message: 'Complete the member questionnaire first',
      });
    const birthDate = member.birthDate;
    const profile = member.profile;
    if (
      !profile.activityLevel ||
      !profile.goal ||
      profile.heightCm == null ||
      profile.weightKg == null
    )
      throw new UnprocessableEntityException({
        code: 'QUESTIONNAIRE_INCOMPLETE',
        message: 'Activity level and goal are required',
      });
    const group = ageGroupAt(birthDate, date);
    const requiredStatus =
      process.env.APP_ENV === 'production'
        ? NutritionRuleStatus.APPROVED
        : NutritionRuleStatus.DEMO;
    const rules = await this.prisma.nutritionRuleSet.findFirst({
      where: {
        status: requiredStatus,
        ageGroup: group,
        OR: [{ effectiveFrom: null }, { effectiveFrom: { lte: date } }],
        AND: [{ OR: [{ effectiveTo: null }, { effectiveTo: { gt: date } }] }],
      },
      include: { coefficients: true },
      orderBy: { version: 'desc' },
    });
    if (!rules)
      throw new UnprocessableEntityException({
        code: 'NO_APPROVED_NUTRITION_RULES',
        message:
          'No eligible approved nutrition rules; manual review is required',
      });
    const c = Object.fromEntries(
      rules.coefficients.map((x) => [x.key, Number(x.value)]),
    );
    const nutrition = calculateNutrition(
      c,
      {
        weightKg: Number(profile.weightKg),
        heightCm: Number(profile.heightCm),
        age: ageAt(birthDate, date),
        activityCode: profile.activityLevel.code,
        goal: profile.goal,
        sportHoursPerWeek: Number(profile.sportHoursPerWeek),
        sportIntensity: profile.sportIntensity,
      },
      rules.version,
    );
    const publications = await this.prisma.menuPublication.findMany({
      where: {
        status: 'PUBLISHED',
        serviceDate: {
          gte: date,
          lt: new Date(date.getTime() + options.days * 86400000),
        },
      },
      include: {
        options: { include: { meal: true }, orderBy: { mealId: 'asc' } },
      },
      orderBy: { serviceDate: 'asc' },
    });
    const meals = await this.prisma.meal.findMany({
      where: {
        id: {
          in: [
            ...new Set(
              publications.flatMap((p) => p.options.map((o) => o.mealId)),
            ),
          ],
        },
        active: true,
      },
      orderBy: { code: 'asc' },
    });
    const allowed: string[] = [];
    const blocked: Record<string, string[]> = {};
    const checked = new Map<
      string,
      Awaited<ReturnType<NutritionService['evaluate']>>
    >();
    for (const meal of meals) {
      const result = await this.evaluate(member, meal.id, [], [], []);
      checked.set(meal.id, result);
      if (result.safe) allowed.push(meal.id);
      else blocked[meal.id] = result.reasons;
    }
    if (!allowed.length) {
      if (options.reportNoSafeMeal)
        await this.prisma.staffTask.create({
          data: {
            type: 'NO_SAFE_MEAL',
            memberId: member.id,
            details: { date: rawDate, blocked },
          },
        });
      throw new UnprocessableEntityException({
        code: 'NO_SAFE_MEAL',
        message: 'No safe meal is available for this member',
        details: { blocked },
      });
    }
    const manualChecks = new Map<string, boolean>();
    for (const s of priorSelections.filter(
      (s) => mapValue(s.safetySnapshot).source === 'MANUAL',
    )) {
      const check = await this.evaluate(
        member,
        s.mealId,
        s.removedIngredientIds as string[],
        s.addedIngredientIds as string[],
        s.addonIds as string[],
      );
      manualChecks.set(
        s.id,
        check.safe &&
          mapValue(s.recipeSnapshot).recipeVersion === check.meal.recipeVersion,
      );
    }
    const history: string[][] = [];
    const proposal: { date: string; meals: unknown[]; totals: Nutrients }[] =
      [];
    const chosen: {
      serviceDate: Date;
      mealType: 'BREAKFAST' | 'LUNCH' | 'DINNER';
      mealId: string;
      menuOptionId: string;
      recipeSnapshot: Prisma.InputJsonValue;
      nutritionSnapshot: Nutrients;
      reasonCodes: string[];
      source: string;
      removedIngredientIds: string[];
      addedIngredientIds: string[];
      addonIds: string[];
    }[] = [];
    const profileVersion = profile.version;
    const preferred = new Set(
      member.foodPreferences
        .filter((x) => x.kind === 'PREFERRED')
        .map((x) => x.ingredientId),
    );
    const disliked = new Set(
      member.foodPreferences
        .filter((x) => x.kind === 'DISLIKED')
        .map((x) => x.ingredientId),
    );
    for (let day = 0; day < options.days; day++) {
      const serviceDate = new Date(date.getTime() + day * 86400000),
        dateText = serviceDate.toISOString().slice(0, 10);
      const publication = publications.find(
        (p) => p.serviceDate.getTime() === serviceDate.getTime(),
      );
      if (!publication)
        throw new UnprocessableEntityException({
          code: 'MENU_NOT_PUBLISHED',
          message: 'Menu has not been published for a required day',
          details: { serviceDate: dateText },
        });
      const types = ['BREAKFAST', 'LUNCH', 'DINNER'] as const;
      const groups = types.map((type) => {
        let options = publication.options.filter((o) => o.mealType === type);
        if (options.some((o) => o.meal.code.startsWith('JTK_')))
          options = options.filter((o) => o.meal.code.startsWith('JTK_'));
        const manual = priorSelections.find(
          (s) =>
            s.serviceDate.getTime() === serviceDate.getTime() &&
            s.mealType === type &&
            mapValue(s.safetySnapshot).source === 'MANUAL' &&
            s.status === 'SAFE',
        );
        if (
          manual &&
          options.some((o) => o.mealId === manual.mealId) &&
          manualChecks.get(manual.id)
        ) {
          const m = checked.get(manual.mealId)!.meal;
          return [
            {
              mealId: m.id,
              code: m.code,
              mealType: type,
              portion: String(
                mapValue(manual.recipeSnapshot).portion ?? 'STANDARD',
              ),
              portionScale: Number(
                mapValue(manual.recipeSnapshot).portionScale ?? 1,
              ),
              nutrition: manual.nutritionSnapshot as unknown as Nutrients,
              preferred: 0,
              disliked: 0,
              reasonCodes: ['MANUAL_SELECTION_PRESERVED'],
            } satisfies Candidate,
          ];
        }
        return options
          .flatMap((option) => {
            const result = checked.get(option.mealId);
            if (!result?.safe) return [];
            const portions = PORTIONS.filter(
              (p) =>
                profile.portionPreference === 'RECOMMENDED' ||
                profile.portionPreference === p.code,
            );
            return portions.map(
              (portion) =>
                ({
                  mealId: option.mealId,
                  code: option.meal.code,
                  mealType: type,
                  portion: portion.code,
                  portionScale: portion.scale,
                  nutrition: recipeNutrition(
                    result.meal.ingredients,
                    portion.scale,
                  ),
                  preferred: result.meal.ingredients.filter((i) =>
                    preferred.has(i.ingredientId),
                  ).length,
                  disliked: result.meal.ingredients.filter((i) =>
                    disliked.has(i.ingredientId),
                  ).length,
                  reasonCodes: [],
                }) satisfies Candidate,
            );
          })
          .sort((a, b) =>
            `${a.code}:${a.portion}`.localeCompare(`${b.code}:${b.portion}`),
          );
      });
      if (groups.some((g) => !g.length))
        throw new UnprocessableEntityException({
          code: 'NO_SAFE_MEAL_FOR_SLOT',
          message: 'There is no suitable published meal for a required slot',
          details: {
            memberId: member.id,
            serviceDate: dateText,
            mealTypes: types.filter((_, i) => !groups[i].length),
            blocked,
          },
        });
      const selected = chooseDay(groups, nutrition, history);
      history.push(selected.map((x) => x.mealId));
      const slots = selected.map((candidate) => {
        const meal = checked.get(candidate.mealId)!.meal;
        const option = publication.options.find(
          (o) => o.mealId === meal.id && o.mealType === candidate.mealType,
        )!;
        const manual = candidate.reasonCodes.includes(
          'MANUAL_SELECTION_PRESERVED',
        )
          ? priorSelections.find(
              (s) =>
                s.serviceDate.getTime() === serviceDate.getTime() &&
                s.mealType === candidate.mealType,
            )
          : undefined;
        const recipeSnapshot = manual
          ? json(manual.recipeSnapshot)
          : json({
              mealId: meal.id,
              code: meal.code,
              recipeVersion: meal.recipeVersion,
              yieldFactor: Number(meal.yieldFactor),
              lossFactor: Number(meal.lossFactor),
              translations: meal.translations,
              portion: candidate.portion,
              portionScale: candidate.portionScale,
              ingredients: meal.ingredients.map((i) => ({
                id: i.ingredientId,
                code: i.ingredient.code,
                amount:
                  amountGrams(i.amount, i.unit, i.ingredient) *
                  candidate.portionScale,
                unit: 'g',
              })),
              removedIngredientIds: [],
              addedIngredientIds: [],
              addonIds: [],
            });
        const source = manual ? 'MANUAL' : 'AUTO';
        chosen.push({
          serviceDate,
          mealType: candidate.mealType as (typeof types)[number],
          mealId: meal.id,
          menuOptionId: option.id,
          recipeSnapshot,
          nutritionSnapshot: candidate.nutrition,
          reasonCodes: candidate.reasonCodes,
          source,
          removedIngredientIds:
            (manual?.removedIngredientIds as string[]) ?? [],
          addedIngredientIds: (manual?.addedIngredientIds as string[]) ?? [],
          addonIds: (manual?.addonIds as string[]) ?? [],
        });
        return {
          ...candidate,
          translations: meal.translations,
          photoUrl: meal.photoUrl,
          menuOptionId: option.id,
          requiresPreferenceConfirmation: candidate.disliked > 0,
          ingredients: meal.ingredients.map((i) => ({
            id: i.ingredientId,
            code: i.ingredient.code,
            nameRu: i.ingredient.nameRu,
            nameKk: i.ingredient.nameKk,
            nameEn: i.ingredient.nameEn,
          })),
          recipeVersion: meal.recipeVersion,
        };
      });
      proposal.push({
        date: dateText,
        meals: slots,
        totals: sumNutrition(slots.map((s) => s.nutrition)),
      });
    }
    return {
      birthDate,
      profile,
      profileVersion,
      group,
      rules,
      nutrition,
      allowed,
      blocked,
      proposal,
      chosen,
    };
  }

  /**
   * The same plan for a visitor without an account. The answers are used for
   * this response only: no member, profile or staff task is created.
   */
  async previewForGuest(dto: GuestPlanDto, now = new Date()) {
    const policy = await this.cutoffs.currentPolicy(now);
    const tomorrow = almatyDate(new Date(now.getTime() + 86400000));
    const startDate = this.cutoffs.decide(policy, 'payment', tomorrow, now)
      .allowed
      ? tomorrow
      : almatyDate(new Date(now.getTime() + 2 * 86400000));
    if (dto.birthDate.slice(0, 10) > startDate)
      throw new UnprocessableEntityException({
        code: 'INVALID_BIRTH_DATE',
        message: 'Birth date cannot be in the future',
      });
    const [activityLevel, dietType] = await Promise.all([
      this.prisma.activityLevel.findUnique({
        where: { id: dto.activityLevelId },
      }),
      this.prisma.dietType.findUnique({
        where: { id: dto.dietTypeId },
        include: { excludedTags: true },
      }),
    ]);
    if (!activityLevel || !dietType)
      throw new UnprocessableEntityException({
        code: 'QUESTIONNAIRE_INCOMPLETE',
        message: 'Activity level and diet are required',
      });
    const member = {
      id: 'guest',
      birthDate: new Date(`${dto.birthDate.slice(0, 10)}T00:00:00.000Z`),
      profile: {
        questionnaireCompletedAt: now,
        allergyDeclarationStatus: dto.allergyDeclarationStatus,
        activityLevel,
        dietType,
        goal: dto.goal,
        heightCm: dto.heightCm,
        weightKg: dto.weightKg,
        sportHoursPerWeek: dto.sportHoursPerWeek,
        sportIntensity: dto.sportIntensity,
        portionPreference: dto.portionPreference,
        version: 0,
      },
      allergies: dto.allergies.map((item) => ({
        allergenId: item.allergenId ?? null,
        freeText: item.freeText ?? null,
        requiresReview: !item.allergenId,
      })),
      foodPreferences: [],
    } as unknown as PlanMember;
    const plan = await this.computePlan(member, startDate, [], {
      days: GUEST_PLAN_DAYS,
      reportNoSafeMeal: false,
    });
    return {
      serviceStartDate: startDate,
      ageGroup: plan.group,
      caloriesKcal: plan.nutrition.caloriesKcal,
      proteinGrams: plan.nutrition.proteinGrams,
      fatGrams: plan.nutrition.fatGrams,
      carbGrams: plan.nutrition.carbGrams,
      menuProposal: plan.proposal,
    };
  }

  async searchAllergies(query: string) {
    query = typeof query === 'string' ? query.slice(0, 200) : '';
    const normalized = normalizeCatalogText(query || '');
    if (!normalized)
      return {
        query: '',
        matches: [],
        requiresConfirmation: true,
        unresolvedText: '',
      };
    const aliases = await this.prisma.catalogAlias.findMany({
      where: { kind: 'ALLERGEN', verified: true },
    });
    const near = (a: string, b: string) => {
      if (a.length < 4 || Math.abs(a.length - b.length) > 1) return false;
      let previous = Array.from({ length: b.length + 1 }, (_, i) => i);
      for (let i = 1; i <= a.length; i++) {
        const row = [i];
        for (let j = 1; j <= b.length; j++)
          row[j] = Math.min(
            row[j - 1] + 1,
            previous[j] + 1,
            previous[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1),
          );
        previous = row;
      }
      return previous[b.length] <= 1;
    };
    const segments = query
      .split(/[,;\n]+/)
      .map((text) => {
        const value = normalizeCatalogText(text);
        const exact = aliases.filter((a) => a.normalized === value);
        const matches = exact.length
          ? exact
          : aliases.filter(
              (a) => a.normalized.includes(value) || near(value, a.normalized),
            );
        return {
          text: text.trim(),
          exact: exact.length > 0,
          codes: [...new Set(matches.map((a) => a.targetCode))],
        };
      })
      .filter((s) => s.text);
    const exact = segments.filter((s) => s.exact);
    const matches = aliases.filter((a) =>
      segments.some((s) => s.codes.includes(a.targetCode)),
    );
    const codes = [...new Set(matches.map((a) => a.targetCode))];
    const allergens = await this.prisma.allergen.findMany({
      where: { code: { in: codes }, active: true },
    });
    return {
      query,
      matches: allergens.map((a) => ({
        ...a,
        matchType: exact.length ? 'EXACT' : 'SUGGESTION',
      })),
      requiresConfirmation: true,
      unresolvedText: segments
        .filter((s) => !s.exact)
        .map((s) => s.text)
        .join(', '),
      segments,
    };
  }
  async confirmRecommendation(
    userId: string,
    memberId: string,
    recommendationId: string,
  ) {
    const member = await this.ownedMember(userId, memberId);
    const rec = await this.prisma.nutritionRecommendation.findFirst({
      where: { id: recommendationId, memberId },
    });
    if (
      !rec ||
      mapValue(rec.inputSnapshot).profileVersion !== member.profile?.version
    )
      throw new UnprocessableEntityException({
        code: 'PLAN_STALE',
        message: 'Recalculate the plan before confirming',
      });
    return this.prisma.$transaction(
      async (tx) => {
        await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${memberId}`}))`;
        const current = await tx.memberProfile.findUniqueOrThrow({
          where: { memberId },
        });
        if (current.version !== mapValue(rec.inputSnapshot).profileVersion)
          throw new UnprocessableEntityException({
            code: 'PLAN_STALE',
            message: 'Questionnaire changed before confirmation',
          });
        const selections = await tx.memberMealSelection.findMany({
          where: {
            memberId,
            serviceDate: {
              gte: rec.serviceStartDate,
              lt: new Date(rec.serviceStartDate.getTime() + 30 * 86400000),
            },
          },
        });
        if (selections.length !== 90)
          throw new UnprocessableEntityException({
            code: 'PLAN_INCOMPLETE',
            message:
              'The plan must contain all required meals before confirmation',
          });
        for (const selection of selections) {
          if (mapValue(selection.safetySnapshot).planId !== rec.id)
            throw new UnprocessableEntityException('Plan changed');
          if (mapValue(selection.safetySnapshot).preferenceConfirmed === true)
            continue;
          await tx.memberMealSelection.update({
            where: { id: selection.id },
            data: {
              safetySnapshot: json({
                ...mapValue(selection.safetySnapshot),
                preferenceConfirmed: true,
              }),
              version: { increment: 1 },
            },
          });
        }
        await tx.nutritionRecommendation.update({
          where: { id: rec.id },
          data: {
            inputSnapshot: json({
              ...mapValue(rec.inputSnapshot),
              preferenceConfirmed: true,
            }),
          },
        });
        return { confirmed: true, recommendationId };
      },
      { timeout: 30000 },
    );
  }
  async validatePlanForPurchase(
    userId: string,
    memberIds: string[],
    startDate: string,
    days = 30,
    expectedRefs?: unknown,
  ) {
    const expected = Array.isArray(expectedRefs)
      ? (expectedRefs as PlanRef[])
      : undefined;
    const planRefs: PlanRef[] = [];
    const from = this.date(startDate),
      to = new Date(from.getTime() + days * 86400000);
    for (const memberId of memberIds) {
      const member = await this.ownedMember(userId, memberId);
      let rec = await this.prisma.nutritionRecommendation.findFirst({
        where: { memberId, serviceStartDate: from },
        orderBy: { createdAt: 'desc' },
      });
      if (
        !expected &&
        (!rec ||
          mapValue(rec.inputSnapshot).profileVersion !==
            member.profile?.version)
      )
        rec = await this.recommend(userId, memberId, startDate);
      if (
        !rec ||
        mapValue(rec.inputSnapshot).profileVersion !== member.profile?.version
      )
        throw new UnprocessableEntityException({
          code: 'PLAN_STALE',
          message: 'Recalculate the meal plan',
        });
      let selections = await this.prisma.memberMealSelection.findMany({
        where: { memberId, serviceDate: { gte: from, lt: to } },
        orderBy: [{ serviceDate: 'asc' }, { mealType: 'asc' }],
      });
      if (selections.length !== days * 3 && !expected) {
        await this.recommend(userId, memberId, startDate);
        selections = await this.prisma.memberMealSelection.findMany({
          where: { memberId, serviceDate: { gte: from, lt: to } },
          orderBy: [{ serviceDate: 'asc' }, { mealType: 'asc' }],
        });
      }
      if (selections.length !== days * 3)
        throw new UnprocessableEntityException({
          code: 'PLAN_INCOMPLETE',
          message: 'Every participant needs three meals for every service day',
        });
      const verified = new Map<
        string,
        Awaited<ReturnType<NutritionService['evaluate']>>
      >();
      for (const s of selections) {
        const safety = mapValue(s.safetySnapshot),
          recipe = mapValue(s.recipeSnapshot);
        if (
          s.status !== 'SAFE' ||
          safety.profileVersion !== member.profile?.version
        )
          throw new UnprocessableEntityException({
            code: 'PLAN_STALE',
            message: 'The plan needs a new restriction check',
          });
        if (safety.preferenceConfirmed === false)
          throw new UnprocessableEntityException({
            code: 'PREFERENCES_CONFIRMATION_REQUIRED',
            message:
              'Confirm the proposed meals containing disliked ingredients',
            details: { memberId, recommendationId: rec.id },
          });
        const key = JSON.stringify([
          s.mealId,
          s.removedIngredientIds,
          s.addedIngredientIds,
          s.addonIds,
        ]);
        let check = verified.get(key);
        if (!check) {
          check = await this.evaluate(
            member,
            s.mealId,
            s.removedIngredientIds as string[],
            s.addedIngredientIds as string[],
            s.addonIds as string[],
          );
          verified.set(key, check);
        }
        if (!check.safe || recipe.recipeVersion !== check.meal.recipeVersion)
          throw new UnprocessableEntityException({
            code: 'PLAN_STALE',
            message: 'Recipe or restrictions changed',
          });
      }
      const checksum = digest(
        selections.map((s) => ({
          id: s.id,
          version: s.version,
          mealId: s.mealId,
          recipe: s.recipeSnapshot,
          nutrition: s.nutritionSnapshot,
        })),
      );
      const ref = {
        memberId,
        recommendationId: rec.id,
        profileVersion: member.profile!.version,
        checksum,
      };
      if (
        expected &&
        !expected.some(
          (e) =>
            e.memberId === ref.memberId &&
            e.recommendationId === ref.recommendationId &&
            e.profileVersion === ref.profileVersion &&
            e.checksum === ref.checksum,
        )
      )
        throw new UnprocessableEntityException({
          code: 'PLAN_STALE',
          message: 'The shown plan changed; refresh the price quote',
        });
      planRefs.push(ref);
    }
    return { planRefs };
  }
  async attachPlanToOrders(
    tx: Prisma.TransactionClient,
    subscriptionId: string,
  ) {
    const subscription = await tx.subscription.findUniqueOrThrow({
      where: { id: subscriptionId },
      include: { purchase: { include: { quote: true } } },
    });
    const input = mapValue(subscription.purchase.quote.inputSnapshot);
    const refs = input.planRefs;
    // The plan covers the whole menu cycle even when fewer days are bought.
    const planDays = Number(
      input.planDays ?? subscription.purchase.quote.serviceDayCount,
    );
    // The original purchase quote is frozen only until initial activation.
    // Later participant additions must preserve existing paid order snapshots.
    if (subscription.purchase.status !== 'PAID' && Array.isArray(refs))
      for (const raw of [...refs].sort((a, b) =>
        String(mapValue(a).memberId).localeCompare(
          String(mapValue(b).memberId),
        ),
      )) {
        const ref = mapValue(raw);
        if (typeof ref.memberId !== 'string')
          throw new UnprocessableEntityException('Invalid frozen plan');
        await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${ref.memberId}`}))`;
        const profile = await tx.memberProfile.findUniqueOrThrow({
          where: { memberId: ref.memberId },
        });
        const selections = await tx.memberMealSelection.findMany({
          where: {
            memberId: ref.memberId,
            serviceDate: {
              gte: subscription.purchase.quote.startDate,
              lt: new Date(
                subscription.purchase.quote.startDate.getTime() +
                  planDays * 86400000,
              ),
            },
          },
          orderBy: [{ serviceDate: 'asc' }, { mealType: 'asc' }],
        });
        const checksum = digest(
          selections.map((s) => ({
            id: s.id,
            version: s.version,
            mealId: s.mealId,
            recipe: s.recipeSnapshot,
            nutrition: s.nutritionSnapshot,
          })),
        );
        if (profile.version !== ref.profileVersion || checksum !== ref.checksum)
          throw new UnprocessableEntityException({
            code: 'PLAN_STALE',
            message: 'The frozen purchase plan changed before activation',
          });
      }
    const orders = await tx.dailyOrder.findMany({
      where: {
        subscriptionId,
        status: 'PLANNED',
        serviceDay: { status: 'PLANNED' },
        lines: { none: {} },
      },
      select: { id: true },
    });
    const cache: HydrationCache = { members: new Map(), checks: new Map() };
    for (const order of orders)
      await this.hydratePlanToOrder(tx, order.id, cache);
  }
  async hydratePlanToOrder(
    tx: Prisma.TransactionClient,
    orderId: string,
    cache: HydrationCache = { members: new Map(), checks: new Map() },
  ) {
    const order = await tx.dailyOrder.findUniqueOrThrow({
      where: { id: orderId },
      include: { subscription: { include: { household: true } } },
    });
    if (!order.memberId) return;
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${order.memberId}`}))`;
    let member = cache.members.get(order.memberId);
    if (!member) {
      member = await this.ownedMember(
        order.subscription.household.ownerUserId,
        order.memberId,
        tx,
      );
      cache.members.set(order.memberId, member);
    }
    let selections = await tx.memberMealSelection.findMany({
      where: { memberId: order.memberId, serviceDate: order.serviceDate },
      include: { meal: { include: { translations: true } } },
    });
    if (selections.length !== 3) {
      await this.createMovedDateSelections(tx, member, order.serviceDate);
      selections = await tx.memberMealSelection.findMany({
        where: { memberId: order.memberId, serviceDate: order.serviceDate },
        include: { meal: { include: { translations: true } } },
      });
    }
    for (const s of selections) {
      const state = mapValue(s.safetySnapshot),
        recipe = mapValue(s.recipeSnapshot);
      if (
        s.status !== 'SAFE' ||
        state.profileVersion !== member.profile?.version ||
        state.preferenceConfirmed === false
      )
        throw new UnprocessableEntityException({
          code: 'PLAN_STALE',
          message: 'The meal plan must be confirmed before activation',
        });
      const cacheKey = JSON.stringify([
        order.memberId,
        s.mealId,
        s.removedIngredientIds,
        s.addedIngredientIds,
        s.addonIds,
      ]);
      let result = cache.checks.get(cacheKey);
      if (!result) {
        await tx.$executeRaw`SELECT id FROM meals WHERE id=${s.mealId}::uuid FOR SHARE`;
        result = await this.evaluate(
          member,
          s.mealId,
          s.removedIngredientIds as string[],
          s.addedIngredientIds as string[],
          s.addonIds as string[],
          tx,
        );
        cache.checks.set(cacheKey, result);
      }
      if (!result.safe || recipe.recipeVersion !== result.meal.recipeVersion)
        throw new UnprocessableEntityException({
          code: 'PLAN_STALE',
          message: 'Recipe changed before activation',
        });
      const data = {
        mealSnapshot: json({
          id: s.meal.id,
          code: s.meal.code,
          translations: s.meal.translations,
          photoUrl: s.meal.photoUrl,
          portion: recipe.portion,
        }),
        recipeSnapshot: json(s.recipeSnapshot),
        modificationSnapshot: json({
          removedIngredientIds: s.removedIngredientIds,
          addedIngredientIds: s.addedIngredientIds,
          addonIds: s.addonIds,
        }),
        nutritionSnapshot: json(s.nutritionSnapshot),
        priceSnapshot: json(s.priceSnapshot),
      };
      await tx.dailyOrderLine.upsert({
        where: { orderId_mealType: { orderId, mealType: s.mealType } },
        create: { orderId, mealType: s.mealType, ...data },
        update: data,
      });
    }
  }
  private async createMovedDateSelections(
    tx: Prisma.TransactionClient,
    member: Awaited<ReturnType<NutritionService['ownedMember']>>,
    date: Date,
  ) {
    const rec = await tx.nutritionRecommendation.findFirst({
      where: { memberId: member.id },
      orderBy: { createdAt: 'desc' },
    });
    if (
      !rec ||
      mapValue(rec.inputSnapshot).profileVersion !== member.profile?.version
    )
      throw new UnprocessableEntityException({
        code: 'PLAN_STALE',
        message: 'Recalculate questionnaire before moving meals',
      });
    const publication = await tx.menuPublication.findUnique({
      where: { serviceDate: date },
      include: { options: { include: { meal: true } } },
    });
    if (!publication || publication.status !== 'PUBLISHED')
      throw new UnprocessableEntityException({
        code: 'MENU_NOT_PUBLISHED',
        message: 'The destination date needs a published menu',
      });
    const checked = new Map<
      string,
      Awaited<ReturnType<NutritionService['evaluate']>>
    >();
    for (const option of publication.options) {
      if (!checked.has(option.mealId))
        checked.set(
          option.mealId,
          await this.evaluate(member, option.mealId, [], [], [], tx),
        );
    }
    const types = ['BREAKFAST', 'LUNCH', 'DINNER'] as const;
    const groups = types.map((type) => {
      let options = publication.options.filter((o) => o.mealType === type);
      if (options.some((o) => o.meal.code.startsWith('JTK_')))
        options = options.filter((o) => o.meal.code.startsWith('JTK_'));
      return options
        .flatMap((o) => {
          const r = checked.get(o.mealId)!;
          if (!r.safe) return [];
          return PORTIONS.filter(
            (p) =>
              member.profile!.portionPreference === 'RECOMMENDED' ||
              p.code === member.profile!.portionPreference,
          ).map((p) => ({
            mealId: o.mealId,
            code: o.meal.code,
            mealType: type,
            portion: p.code,
            portionScale: p.scale,
            nutrition: recipeNutrition(r.meal.ingredients, p.scale),
            preferred: r.meal.ingredients.filter((i) =>
              member.foodPreferences.some(
                (x) =>
                  x.ingredientId === i.ingredientId && x.kind === 'PREFERRED',
              ),
            ).length,
            disliked: r.meal.ingredients.filter((i) =>
              member.foodPreferences.some(
                (x) =>
                  x.ingredientId === i.ingredientId && x.kind === 'DISLIKED',
              ),
            ).length,
            reasonCodes: [],
          }));
        })
        .sort((a, b) =>
          `${a.code}:${a.portion}`.localeCompare(`${b.code}:${b.portion}`),
        );
    });
    const chosen = chooseDay(
      groups,
      {
        caloriesKcal: rec.caloriesKcal,
        proteinGrams: Number(rec.proteinGrams),
        fatGrams: Number(rec.fatGrams),
        carbGrams: Number(rec.carbGrams),
      },
      [],
    );
    if (chosen.some((s) => s.disliked))
      throw new UnprocessableEntityException({
        code: 'PREFERENCES_CONFIRMATION_REQUIRED',
        message: 'The moved day needs confirmation of disliked ingredients',
      });
    for (const s of chosen) {
      const meal = checked.get(s.mealId)!.meal;
      const option = publication.options.find((o) => o.mealId === s.mealId)!;
      await tx.memberMealSelection.create({
        data: {
          memberId: member.id,
          serviceDate: date,
          mealType: s.mealType as (typeof types)[number],
          mealId: meal.id,
          menuOptionId: option.id,
          removedIngredientIds: [],
          addedIngredientIds: [],
          addonIds: [],
          status: 'SAFE',
          safetySnapshot: json({
            source: 'AUTO',
            planId: rec.id,
            profileVersion: member.profile!.version,
            preferenceConfirmed: true,
            reasonCodes: s.reasonCodes,
          }),
          recipeSnapshot: json({
            mealId: meal.id,
            code: meal.code,
            recipeVersion: meal.recipeVersion,
            translations: meal.translations,
            yieldFactor: Number(meal.yieldFactor),
            lossFactor: Number(meal.lossFactor),
            portion: s.portion,
            portionScale: s.portionScale,
            ingredients: meal.ingredients.map((i) => ({
              id: i.ingredientId,
              code: i.ingredient.code,
              amount:
                amountGrams(i.amount, i.unit, i.ingredient) * s.portionScale,
              unit: 'g',
            })),
          }),
          nutritionSnapshot: json(s.nutrition),
          priceSnapshot: {
            currency: 'KZT',
            mealReplacementKzt: 0,
            totalKzt: 0,
          },
        },
      });
    }
  }
  async assertAddonForMember(
    tx: Prisma.TransactionClient,
    memberId: string,
    addonId: string,
    requireStock = true,
  ) {
    const m = await tx.householdMember.findUniqueOrThrow({
      where: { id: memberId },
      include: { household: true },
    });
    const member = await this.ownedMember(
      m.household.ownerUserId,
      memberId,
      tx,
    );
    const addon = await tx.addon.findUnique({
      where: { id: addonId },
      include: {
        ingredients: {
          include: { ingredient: { include: { allergens: true, tags: true } } },
        },
      },
    });
    const allergies = new Set(
        member.allergies.flatMap((a) => (a.allergenId ? [a.allergenId] : [])),
      ),
      tags = new Set(
        member.profile?.dietType?.excludedTags.map((t) => t.tagId),
      );
    if (
      !addon?.active ||
      !addon.verified ||
      !addon.isHalal ||
      (requireStock && addon.stockUnits <= 0) ||
      !addon.ingredients.length ||
      !member.profile?.questionnaireCompletedAt ||
      member.profile.allergyDeclarationStatus === 'NOT_ANSWERED' ||
      member.allergies.some((a) => a.freeText || a.requiresReview) ||
      addon.ingredients.some(
        (i) =>
          !i.ingredient.verified ||
          !i.ingredient.isHalal ||
          i.ingredient.allergens.some((a) => allergies.has(a.allergenId)) ||
          i.ingredient.tags.some((t) => tags.has(t.tagId)),
      )
    )
      throw new UnprocessableEntityException({
        code: 'UNSAFE_ADDON',
        message: 'This addition is unavailable for the selected member',
      });
    return addon;
  }
  async select(userId: string, memberId: string, dto: SelectMealDto) {
    const member = await this.ownedMember(userId, memberId);
    const policy = await this.cutoffs.currentPolicy();
    this.cutoffs.assertOpen(policy, 'menu', dto.serviceDate);
    const option = await this.prisma.publishedMenuOption.findFirst({
      where: {
        mealId: dto.mealId,
        mealType: dto.mealType,
        publication: {
          serviceDate: this.date(dto.serviceDate),
          status: 'PUBLISHED',
        },
      },
    });
    if (!option)
      throw new UnprocessableEntityException({
        code: 'MEAL_NOT_PUBLISHED_FOR_SLOT',
        message: 'Meal is not a published option for this date and slot',
      });
    const result = await this.evaluate(
      member,
      dto.mealId,
      dto.removedIngredientIds,
      dto.addedIngredientIds,
      dto.addonIds,
    );
    if (!result.safe) {
      await this.prisma.staffTask.create({
        data: {
          type: 'UNSAFE_MEAL_ATTEMPT',
          memberId,
          details: { mealId: dto.mealId, reasons: result.reasons },
        },
      });
      throw new UnprocessableEntityException({
        code: 'UNSAFE_MEAL_SELECTION',
        message: 'This meal is unsafe for this member',
        details: { reasons: result.reasons },
      });
    }
    if (result.meal.mealType !== dto.mealType)
      throw new UnprocessableEntityException({
        code: 'MEAL_TYPE_MISMATCH',
        message: 'Meal does not match selected meal type',
      });
    const additions = await this.prisma.mealAllowedAddition.findMany({
      where: {
        mealId: dto.mealId,
        ingredientId: { in: dto.addedIngredientIds },
      },
      include: { ingredient: { include: { allergens: true } } },
    });
    const addons = await this.prisma.addon.findMany({
      where: { id: { in: dto.addonIds } },
      include: { ingredients: { include: { ingredient: true } } },
    });
    const removed = new Set(dto.removedIngredientIds);
    const baseIngredients = result.meal.ingredients.filter(
      (item) => !removed.has(item.ingredientId),
    );
    const previous = await this.prisma.memberMealSelection.findUnique({
      where: {
        memberId_serviceDate_mealType: {
          memberId,
          serviceDate: this.date(dto.serviceDate),
          mealType: dto.mealType,
        },
      },
    });
    const portion =
      PORTIONS.find(
        (p) =>
          p.code ===
          (dto.portion ??
            mapValue(previous?.recipeSnapshot).portion ??
            member.profile?.portionPreference),
      ) ?? PORTIONS[1];
    const nutritionItems = [
      ...baseIngredients.map((item) => ({
        ingredient: item.ingredient,
        amount:
          amountGrams(item.amount, item.unit, item.ingredient) * portion.scale,
        unit: 'g',
      })),
      ...additions.map((item) => ({
        ingredient: item.ingredient,
        amount: Number(item.amountGrams),
        unit: 'g',
      })),
      ...addons.flatMap((addon) =>
        addon.ingredients.map((item) => ({
          ingredient: item.ingredient,
          amount: Number(item.amount),
          unit: item.unit,
        })),
      ),
    ];
    const totals = recipeNutrition(nutritionItems);
    const addonPriceKzt = addons.reduce((sum, item) => sum + item.priceKzt, 0);
    const additionPriceKzt = additions.reduce(
      (sum, item) => sum + item.priceKzt,
      0,
    );
    const data = {
      mealId: dto.mealId,
      menuOptionId: option.id,
      removedIngredientIds: dto.removedIngredientIds,
      addedIngredientIds: dto.addedIngredientIds,
      addonIds: dto.addonIds,
      status: 'SAFE' as const,
      safetySnapshot: {
        checkedAt: new Date().toISOString(),
        reasons: [],
        source: 'MANUAL',
        profileVersion: member.profile!.version,
        preferenceConfirmed: true,
        planId: mapValue(previous?.safetySnapshot).planId ?? null,
      } as Prisma.InputJsonValue,
      recipeSnapshot: {
        mealId: result.meal.id,
        code: result.meal.code,
        recipeVersion: result.meal.recipeVersion,
        yieldFactor: Number(result.meal.yieldFactor),
        lossFactor: Number(result.meal.lossFactor),
        translations: result.meal.translations,
        portion: portion.code,
        portionScale: portion.scale,
        ingredients: baseIngredients
          .map((item) => ({
            id: item.ingredient.id,
            code: item.ingredient.code,
            amount:
              amountGrams(item.amount, item.unit, item.ingredient) *
              portion.scale,
            unit: 'g',
          }))
          .concat(
            additions.map((item) => ({
              id: item.ingredient.id,
              code: item.ingredient.code,
              amount: Number(item.amountGrams),
              unit: 'g',
            })),
          ),
        removedIngredientIds: dto.removedIngredientIds,
        addedIngredientIds: dto.addedIngredientIds,
        addonIds: dto.addonIds,
      } as Prisma.InputJsonValue,
      nutritionSnapshot: totals as Prisma.InputJsonValue,
      priceSnapshot: {
        currency: 'KZT',
        mealReplacementKzt: 0,
        additionPriceKzt,
        addonPriceKzt,
        totalKzt: additionPriceKzt + addonPriceKzt,
      } as Prisma.InputJsonValue,
    };
    return this.prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${memberId}`}))`;
      const currentMember = await this.ownedMember(userId, memberId, tx);
      const currentSafety = await this.evaluate(
        currentMember,
        dto.mealId,
        dto.removedIngredientIds,
        dto.addedIngredientIds,
        dto.addonIds,
        tx,
      );
      if (
        !currentSafety.safe ||
        currentMember.profile?.version !== member.profile?.version ||
        currentSafety.meal.recipeVersion !== result.meal.recipeVersion
      )
        throw new UnprocessableEntityException({
          code: 'MEAL_SAFETY_CHANGED',
          message: 'The meal or questionnaire changed during selection',
        });
      const selection = await tx.memberMealSelection.upsert({
        where: {
          memberId_serviceDate_mealType: {
            memberId,
            serviceDate: this.date(dto.serviceDate),
            mealType: dto.mealType,
          },
        },
        create: {
          memberId,
          serviceDate: this.date(dto.serviceDate),
          mealType: dto.mealType,
          ...data,
        },
        update: { ...data, version: { increment: 1 } },
      });
      const order = await tx.dailyOrder.findFirst({
        where: {
          memberId,
          serviceDate: this.date(dto.serviceDate),
          subscription: { status: { in: ['ACTIVE', 'PAUSED'] } },
        },
      });
      if (order)
        await tx.dailyOrderLine.upsert({
          where: {
            orderId_mealType: { orderId: order.id, mealType: dto.mealType },
          },
          create: {
            orderId: order.id,
            mealType: dto.mealType,
            mealSnapshot: {
              id: result.meal.id,
              code: result.meal.code,
              translations: result.meal.translations,
            },
            recipeSnapshot: data.recipeSnapshot,
            modificationSnapshot: {
              removedIngredientIds: dto.removedIngredientIds,
              addedIngredientIds: dto.addedIngredientIds,
              addonIds: dto.addonIds,
            },
            nutritionSnapshot: data.nutritionSnapshot,
            priceSnapshot: data.priceSnapshot,
          },
          update: {
            mealSnapshot: {
              id: result.meal.id,
              code: result.meal.code,
              translations: result.meal.translations,
            },
            recipeSnapshot: data.recipeSnapshot,
            modificationSnapshot: {
              removedIngredientIds: dto.removedIngredientIds,
              addedIngredientIds: dto.addedIngredientIds,
              addonIds: dto.addonIds,
            },
            nutritionSnapshot: data.nutritionSnapshot,
            priceSnapshot: data.priceSnapshot,
          },
        });
      return selection;
    });
  }
  async listMeals() {
    const meals = await this.prisma.meal.findMany({
      where: { active: true },
      include: { translations: true },
      orderBy: { code: 'asc' },
    });
    return meals.some((meal) => meal.code.startsWith('JTK_'))
      ? meals.filter((meal) => !meal.code.startsWith('DEMO_'))
      : meals;
  }
  async listAddons() {
    const addons = await this.prisma.addon.findMany({
      where: { active: true, stockUnits: { gt: 0 } },
      include: { ingredients: { include: { ingredient: true } } },
      orderBy: { code: 'asc' },
    });
    return addons.some((addon) => addon.code.startsWith('JTK_'))
      ? addons.filter((addon) => !addon.code.startsWith('DEMO_'))
      : addons;
  }
  async review(userId: string, mealId: string, dto: MealReviewDto) {
    const line = await this.prisma.dailyOrderLine.findUnique({
      where: { id: dto.dailyOrderLineId },
      include: {
        order: {
          include: {
            subscription: {
              select: { household: { select: { ownerUserId: true } } },
            },
            dailyFulfillment: { select: { status: true } },
          },
        },
      },
    });
    const mealSnapshot = line?.mealSnapshot as { id?: string } | undefined;
    if (
      !line ||
      line.order.subscription.household.ownerUserId !== userId ||
      mealSnapshot?.id !== mealId ||
      (line.order.status !== 'DELIVERED' &&
        line.order.dailyFulfillment?.status !== 'DELIVERED') ||
      !line.order.memberId
    )
      throw new UnprocessableEntityException({
        code: 'REVIEW_REQUIRES_DELIVERY',
        message: 'A review must reference your own delivered daily order line',
      });
    return this.prisma.$transaction(async (tx) => {
      const review = await tx.mealReview.upsert({
        where: {
          mealId_memberId_serviceDate: {
            mealId,
            memberId: line.order.memberId!,
            serviceDate: line.order.serviceDate,
          },
        },
        create: {
          mealId,
          memberId: line.order.memberId!,
          authorUserId: userId,
          serviceDate: line.order.serviceDate,
          dailyOrderLineId: line.id,
          rating: dto.rating,
          comment: dto.comment?.trim() || null,
          locale: dto.locale,
        },
        update: {
          dailyOrderLineId: line.id,
          status: 'PUBLISHED',
          deletedAt: null,
          rating: dto.rating,
          comment: dto.comment?.trim() || null,
          locale: dto.locale,
        },
      });
      const aggregate = await tx.mealReview.aggregate({
        where: { mealId, status: 'PUBLISHED', deletedAt: null },
        _avg: { rating: true },
        _count: { rating: true },
      });
      await tx.meal.update({
        where: { id: mealId },
        data: {
          ratingAverage: aggregate._avg.rating ?? 0,
          ratingCount: aggregate._count.rating,
        },
      });
      return review;
    });
  }

  async listReviews(mealId: string) {
    const rows = await this.prisma.mealReview.findMany({
      where: { mealId, status: 'PUBLISHED', deletedAt: null },
      select: {
        id: true,
        rating: true,
        comment: true,
        locale: true,
        createdAt: true,
        author: { select: { firstName: true } },
      },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
    return rows.map(({ author, ...row }) => ({
      ...row,
      authorDisplayName: `${author.firstName.trim().slice(0, 1) || 'J'}.`,
    }));
  }

  async myReviews(userId: string) {
    const rows = await this.prisma.mealReview.findMany({
      where: { authorUserId: userId, deletedAt: null },
      select: {
        id: true,
        rating: true,
        comment: true,
        locale: true,
        status: true,
        serviceDate: true,
        createdAt: true,
        meal: { select: { code: true, translations: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
    return rows.map(({ meal, ...row }) => ({
      ...row,
      mealName:
        meal.translations.find((item) => item.locale === row.locale)?.name ??
        meal.translations.find((item) => item.locale === 'kk')?.name ??
        meal.translations.find((item) => item.locale === 'ru')?.name ??
        meal.code,
    }));
  }

  async deleteReview(userId: string, reviewId: string) {
    const review = await this.prisma.mealReview.findFirst({
      where: { id: reviewId, authorUserId: userId, deletedAt: null },
    });
    if (!review) throw new NotFoundException('Review not found');
    await this.prisma.$transaction(async (tx) => {
      await tx.mealReview.update({
        where: { id: reviewId },
        data: { status: 'DELETED', deletedAt: new Date() },
      });
      const aggregate = await tx.mealReview.aggregate({
        where: { mealId: review.mealId, status: 'PUBLISHED', deletedAt: null },
        _avg: { rating: true },
        _count: { rating: true },
      });
      await tx.meal.update({
        where: { id: review.mealId },
        data: {
          ratingAverage: aggregate._avg.rating ?? 0,
          ratingCount: aggregate._count.rating,
        },
      });
    });
    return { id: reviewId, status: 'DELETED' as const };
  }
}
