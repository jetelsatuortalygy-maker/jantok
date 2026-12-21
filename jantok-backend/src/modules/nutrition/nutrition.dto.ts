import {
  ArrayUnique,
  IsArray,
  IsDateString,
  IsEnum,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { MealType } from '@prisma/client';
import { QuestionnaireDto } from '../households/household.dto.js';
export class RecommendationDto {
  @IsDateString() serviceStartDate!: string;
}
/** Questionnaire answers of a visitor who has not registered yet. */
export class GuestPlanDto extends QuestionnaireDto {
  @IsDateString() birthDate!: string;
}
export class ConfirmRecommendationDto {
  @IsUUID() recommendationId!: string;
}
export class SelectMealDto {
  @IsOptional() @IsIn(['SMALL', 'STANDARD', 'LARGE']) portion?: string;
  @IsUUID() mealId!: string;
  @IsDateString() serviceDate!: string;
  @IsEnum(MealType) mealType!: MealType;
  @IsArray()
  @ArrayUnique()
  @IsUUID('4', { each: true })
  removedIngredientIds!: string[];
  @IsArray()
  @ArrayUnique()
  @IsUUID('4', { each: true })
  addedIngredientIds!: string[];
  @IsArray() @ArrayUnique() @IsUUID('4', { each: true }) addonIds!: string[];
}
export class MealReviewDto {
  @IsUUID() dailyOrderLineId!: string;
  @IsInt() @Min(1) @Max(5) rating!: number;
  @IsOptional() @IsString() @MaxLength(1000) comment?: string;
  @IsIn(['kk', 'ru', 'en']) locale!: string;
}
