import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service.js';
import { NutritionService } from '../nutrition/nutrition.service.js';
import { PORTIONS, recipeNutrition } from '../nutrition/plan-engine.js';
import { CutoffService, cutoffDecision } from '../cutoff/cutoff.service.js';

const DAY = 86400000;

@Injectable()
export class MenuService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly nutrition: NutritionService,
    private readonly cutoff: CutoffService,
  ) {}

  async weekly(userId: string, from?: string) {
    const household = await this.prisma.household.findFirst({
      where: { ownerUserId: userId, deletedAt: null },
      include: {
        members: { where: { deletedAt: null, status: 'ACTIVE' } },
        subscriptions: {
          where: { status: { in: ['ACTIVE', 'PAUSED'] } },
          include: { serviceDays: true, cutoffPolicy: true },
          take: 1,
        },
      },
    });
    if (!household) throw new NotFoundException('Household not found');
    const now = new Date();
    const policy =
      household.subscriptions[0]?.cutoffPolicy ??
      (await this.cutoff.currentPolicy(now).catch(() => null));
    const start = from
      ? new Date(`${from}T00:00:00.000Z`)
      : new Date(
          `${new Intl.DateTimeFormat('en-CA', {
            timeZone: 'Asia/Almaty',
            year: 'numeric',
            month: '2-digit',
            day: '2-digit',
          }).format(new Date())}T00:00:00.000Z`,
        );
    const end = new Date(start.getTime() + 7 * DAY);
    const publications = await this.prisma.menuPublication.findMany({
      where: {
        status: 'PUBLISHED',
        serviceDate: { gte: start, lt: end },
      },
      include: {
        options: {
          include: {
            meal: {
              include: {
                translations: true,
                ingredients: {
                  include: {
                    ingredient: {
                      include: { allergens: { include: { allergen: true } } },
                    },
                  },
                },
                allergenRisks: { include: { allergen: true } },
                allowedAdditions: { include: { ingredient: true } },
                reviews: {
                  orderBy: { createdAt: 'desc' },
                  take: 10,
                  select: {
                    rating: true,
                    comment: true,
                    locale: true,
                    createdAt: true,
                  },
                },
              },
            },
          },
          orderBy: [
            { mealType: 'asc' },
            { recommended: 'desc' },
            { sortOrder: 'asc' },
          ],
        },
      },
      orderBy: { serviceDate: 'asc' },
    });
    const members = await Promise.all(
      household.members.map((member) =>
        this.nutrition.ownedMember(userId, member.id),
      ),
    );
    const days = [];
    const selections = await this.prisma.memberMealSelection.findMany({
      where: {
        memberId: { in: household.members.map((m) => m.id) },
        serviceDate: { gte: start, lt: end },
      },
      include: { meal: { include: { translations: true } } },
    });
    const safetyCache = new Map<
      string,
      Awaited<ReturnType<NutritionService['evaluate']>>
    >();
    for (const publication of publications) {
      const options = [];
      const publishedOptions = publication.options.some((o) =>
        o.meal.code.startsWith('JTK_'),
      )
        ? publication.options.filter((o) => o.meal.code.startsWith('JTK_'))
        : publication.options;
      for (const option of publishedOptions) {
        const memberSafety = [];
        for (const member of members) {
          const key = `${member.id}:${option.mealId}`;
          let result = safetyCache.get(key);
          if (!result) {
            result = await this.nutrition.evaluate(
              member,
              option.mealId,
              [],
              [],
              [],
            );
            safetyCache.set(key, result);
          }
          memberSafety.push({
            memberId: member.id,
            safe: result.safe,
            reasons: result.reasons,
          });
        }
        const n = recipeNutrition(option.meal.ingredients);
        options.push({
          ...option,
          meal: {
            ...option.meal,
            ...n,
            servingWeightGrams: n.weightGrams,
            portions: PORTIONS.map((p) => ({
              ...p,
              nutrition: recipeNutrition(option.meal.ingredients, p.scale),
            })),
          },
          memberSafety,
        });
      }
      const serviceDay = household.subscriptions[0]?.serviceDays.find(
        (item) =>
          item.serviceDate.getTime() === publication.serviceDate.getTime(),
      );
      const serviceDate = publication.serviceDate.toISOString().slice(0, 10);
      const change = policy
        ? cutoffDecision(serviceDate, policy.menuMinutes, now)
        : null;
      days.push({
        serviceDate,
        serviceDayStatus: serviceDay?.status ?? null,
        // When meal changes for this date close (Asia/Almaty, the day before).
        changeDeadline: change?.deadline.toISOString() ?? null,
        changesOpen: change?.allowed ?? false,
        options,
        selections: selections.filter(
          (s) => s.serviceDate.getTime() === publication.serviceDate.getTime(),
        ),
      });
    }
    return { from: start.toISOString().slice(0, 10), days };
  }
}
