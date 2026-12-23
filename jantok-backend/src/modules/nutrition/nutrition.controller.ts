import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
} from '@nestjs/common';
import {
  CurrentAuth,
  Public,
  RequestId,
  type AuthContext,
} from '../../common/auth-context.js';
import { NutritionService } from './nutrition.service.js';
import {
  MealReviewDto,
  RecommendationDto,
  SelectMealDto,
  ConfirmRecommendationDto,
  GuestPlanDto,
} from './nutrition.dto.js';
import { FamilyAccessService } from '../family/family-access.service.js';
import { AuditService } from '../audit/audit.service.js';
@Controller()
export class NutritionController {
  constructor(
    private readonly service: NutritionService,
    private readonly family: FamilyAccessService,
    private readonly audit: AuditService,
  ) {}
  @Public() @Post('public/plan') guestPlan(@Body() dto: GuestPlanDto) {
    return this.service.previewForGuest(dto);
  }
  @Public() @Get('catalogs/allergy-search') allergySearch(
    @Query('q') q: string,
  ) {
    return this.service.searchAllergies(q);
  }
  @Post('members/:id/recommendations/confirm') confirm(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: ConfirmRecommendationDto,
  ) {
    return this.service.confirmRecommendation(
      auth.userId,
      id,
      dto.recommendationId,
    );
  }
  @Get('meals') meals() {
    return this.service.listMeals();
  }
  @Get('addons') addons() {
    return this.service.listAddons();
  }
  @Post('members/:id/recommendations') recommend(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: RecommendationDto,
  ) {
    return this.service.recommend(auth.userId, id, dto.serviceStartDate);
  }
  @Post('members/:id/meal-selections') async select(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: SelectMealDto,
    @RequestId() requestId: string,
  ) {
    const ownerId = await this.family.familyOwnerId(auth.userId);
    const result = await this.service.select(ownerId, id, dto);
    if (ownerId !== auth.userId)
      await this.audit.record({
        actorUserId: auth.userId,
        action: 'CO_ADULT_MEAL_SELECTED',
        entityType: 'HouseholdMember',
        entityId: id,
        newValues: {
          serviceDate: dto.serviceDate,
          mealType: dto.mealType,
          mealId: dto.mealId,
        },
        requestId,
      });
    return result;
  }
  @Post('meals/:id/reviews') review(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: MealReviewDto,
  ) {
    return this.service.review(auth.userId, id, dto);
  }
  @Public()
  @Get('meals/:id/reviews')
  reviews(@Param('id') id: string) {
    return this.service.listReviews(id);
  }
  @Get('reviews')
  myReviews(@CurrentAuth() auth: AuthContext) {
    return this.service.myReviews(auth.userId);
  }
  @Delete('reviews/:id')
  deleteReview(@CurrentAuth() auth: AuthContext, @Param('id') id: string) {
    return this.service.deleteReview(auth.userId, id);
  }
}
