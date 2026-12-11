import { Injectable, UnprocessableEntityException } from '@nestjs/common';
import { MealSelectionStatus, Prisma } from '@prisma/client';
import { NutritionService } from './nutrition.service.js';

type JsonMap = Record<string, unknown>;

function object(value: Prisma.JsonValue): JsonMap {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? (value as JsonMap)
    : {};
}

function ids(value: unknown): string[] | null {
  return Array.isArray(value) && value.every((item) => typeof item === 'string')
    ? value
    : null;
}

function sameIds(left: string[], right: string[]) {
  return [...left].sort().join('\0') === [...right].sort().join('\0');
}

@Injectable()
export class OrderSafetyService {
  constructor(private readonly nutrition: NutritionService) {}

  async assertFulfillment(db: Prisma.TransactionClient, fulfillmentId: string) {
    const lines = await db.dailyOrderLine.findMany({
      where: { order: { dailyFulfillmentId: fulfillmentId } },
      select: { id: true },
    });
    if (lines.length === 0)
      throw new UnprocessableEntityException({
        code: 'EMPTY_ORDER_NOT_SAFE',
        message: 'The paid delivery has no approved meals',
      });
    for (const line of lines) await this.assertOrderLine(db, line.id);
    const fulfillment = await db.dailyFulfillment.findUniqueOrThrow({
      where: { id: fulfillmentId },
    });
    const extras = await db.standaloneAddonOrder.findMany({
      where: {
        serviceDayId: fulfillment.serviceDayId,
        status: { notIn: ['CANCELLED', 'DELIVERED', 'REFUNDED'] },
      },
      include: { participant: true },
    });
    for (const extra of extras) {
      if (extra.status === 'AWAITING_DECISION')
        throw new UnprocessableEntityException({
          code: 'ADDON_DECISION_REQUIRED',
          message: 'Choose delivery or refund for the moved addition',
        });
      if (!extra.participant.memberId)
        throw new UnprocessableEntityException({
          code: 'ADDON_RECIPIENT_REVIEW_REQUIRED',
          message: 'An addition needs a verified recipient',
        });
      await this.nutrition.assertAddonForMember(
        db,
        extra.participant.memberId,
        extra.addonId,
        false,
      );
    }
    const recurring = await db.recurringAddonAllocation.findMany({
      where: {
        serviceDayId: fulfillment.serviceDayId,
        status: { notIn: ['CANCELLED', 'DELIVERED', 'REFUNDED'] },
      },
      include: { plan: { include: { participant: true } } },
    });
    for (const allocation of recurring) {
      if (!allocation.plan.participant?.memberId)
        throw new UnprocessableEntityException({
          code: 'ADDON_RECIPIENT_REVIEW_REQUIRED',
          message: 'A recurring addition needs a verified recipient',
        });
      await this.nutrition.assertAddonForMember(
        db,
        allocation.plan.participant.memberId,
        allocation.plan.addonId,
        false,
      );
    }
  }

  async assertOrderLine(db: Prisma.TransactionClient, lineId: string) {
    const line = await db.dailyOrderLine.findUnique({
      where: { id: lineId },
      include: {
        order: {
          include: {
            participant: { include: { guest: true } },
            subscription: {
              select: { household: { select: { ownerUserId: true } } },
            },
          },
        },
      },
    });
    if (!line)
      throw new UnprocessableEntityException('Order line is unavailable');
    const memberId = line.order.memberId;
    if (!memberId) {
      const allergies = line.order.participant.guest?.allergySnapshot;
      const declaration = allergies ? object(allergies) : {};
      const declaredIds = ids(declaration.allergenIds);
      if (
        Object.keys(declaration).length !== 1 ||
        !declaredIds ||
        declaredIds.length !== 0
      )
        throw new UnprocessableEntityException({
          code: 'GUEST_ALLERGY_REQUIRES_REVIEW',
          message:
            'A guest needs an explicit no-allergy declaration or a verified plan',
        });
      return;
    }
    // Questionnaire updates take the same lock before changing restrictions.
    await db.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${`allergy:${memberId}`}))`;
    const selection = await db.memberMealSelection.findUnique({
      where: {
        memberId_serviceDate_mealType: {
          memberId,
          serviceDate: line.order.serviceDate,
          mealType: line.mealType,
        },
      },
    });
    const meal = object(line.mealSnapshot);
    const recipe = object(line.recipeSnapshot);
    const modification = object(line.modificationSnapshot);
    const removed = ids(modification.removedIngredientIds);
    const added = ids(modification.addedIngredientIds);
    const addons = ids(modification.addonIds);
    const selectedRemoved = ids(selection?.removedIngredientIds);
    const selectedAdded = ids(selection?.addedIngredientIds);
    const selectedAddons = ids(selection?.addonIds);
    if (
      !selection ||
      selection.status !== MealSelectionStatus.SAFE ||
      selection.mealId !== meal.id ||
      !removed ||
      !added ||
      !addons ||
      !selectedRemoved ||
      !selectedAdded ||
      !selectedAddons ||
      !sameIds(removed, selectedRemoved) ||
      !sameIds(added, selectedAdded) ||
      !sameIds(addons, selectedAddons)
    )
      throw new UnprocessableEntityException({
        code: 'ORDER_SAFETY_REVIEW_REQUIRED',
        message: 'The ordered meal no longer matches an approved selection',
      });
    const member = await this.nutrition.ownedMember(
      line.order.subscription.household.ownerUserId,
      memberId,
      db,
    );
    const result = await this.nutrition.evaluate(
      member,
      selection.mealId,
      removed,
      added,
      addons,
      db,
    );
    const snapshotIngredients = ids(
      Array.isArray(recipe.ingredients)
        ? recipe.ingredients.map((item) => object(item as Prisma.JsonValue).id)
        : null,
    );
    const currentIngredients = result.meal.ingredients
      .filter(
        (item) => !(removed.includes(item.ingredientId) && item.removable),
      )
      .map((item) => item.ingredientId)
      .concat(added);
    if (
      !result.safe ||
      result.meal.mealType !== line.mealType ||
      recipe.recipeVersion !== result.meal.recipeVersion ||
      !snapshotIngredients ||
      !sameIds(snapshotIngredients, currentIngredients)
    )
      throw new UnprocessableEntityException({
        code: 'ORDER_ALLERGEN_OR_RECIPE_CONFLICT',
        message: 'The meal needs a new safety review before preparation',
      });
  }
}
