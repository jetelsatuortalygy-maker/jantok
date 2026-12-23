import {
  ArrayMinSize,
  ArrayUnique,
  IsBoolean,
  IsDateString,
  IsInt,
  IsOptional,
  IsObject,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
  IsPositive,
  IsIn,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';
import { MEAL_SCHEDULE_KINDS } from './calendar-policy.js';

export class MealScheduleDto {
  @IsIn(MEAL_SCHEDULE_KINDS) kind!: (typeof MEAL_SCHEDULE_KINDS)[number];
  @ValidateIf((dto: MealScheduleDto) => dto.kind === 'WEEKDAYS')
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsInt({ each: true })
  @Min(1, { each: true })
  @Max(7, { each: true })
  weekdays: number[] = [];
  @IsInt() @Min(1) @Max(4) weeks!: number;
}

export class CreateQuoteDto {
  @IsUUID() addressId!: string;
  @IsDateString() startDate!: string;
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsUUID('4', { each: true })
  memberIds!: string[];
  @IsOptional() @IsInt() @Min(0) bonusKzt = 0;
  @IsOptional() @IsInt() @Min(0) @Max(30) guestDays = 0;
  @IsOptional() @IsString() @MaxLength(64) promoCode?: string;
  /** Payment per day for the picked days; without it, the 30-day price. */
  @IsOptional()
  @IsObject()
  @ValidateNested()
  @Type(() => MealScheduleDto)
  schedule?: MealScheduleDto;
}

export class CheckoutDto {
  @IsUUID() quoteId!: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
  @IsOptional() @IsBoolean() autoRenew = false;
}

export class SkipDayDto {
  @IsDateString() serviceDate!: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
}

export class PauseDto {
  @IsDateString() startDate!: string;
  @IsDateString() endDate!: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
}

export class ResumeDto {
  @IsDateString() resumeDate!: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
}

export class ResolveAddonDto {
  @IsIn(['MOVE', 'REFUND']) action!: 'MOVE' | 'REFUND';
  @IsOptional() @IsDateString() serviceDate?: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
}

export class MemberChangeQuoteDto {
  @IsUUID() memberId!: string;
  @IsOptional() @IsInt() @Min(0) bonusKzt = 0;
}

export class GuestChangeQuoteDto {
  @IsString() @MinLength(1) displayName!: string;
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsDateString({}, { each: true })
  serviceDates!: string[];
  @IsObject() nutritionSnapshot!: Record<string, unknown>;
  @IsObject() allergySnapshot!: Record<string, unknown>;
  @IsOptional() @IsInt() @Min(0) bonusKzt = 0;
}

export class ChangeCheckoutDto {
  @IsUUID() quoteId!: string;
  @IsString() @MinLength(8) idempotencyKey!: string;
}

export class AutoRenewDto {
  @IsBoolean() enabled!: boolean;
  @IsOptional() @IsUUID() paymentMethodId?: string;
  @IsOptional() @IsBoolean() termsAccepted = false;
}

export class StandaloneAddonQuoteDto {
  @IsUUID() memberId!: string;
  @IsUUID() addonId!: string;
  @IsDateString() serviceDate!: string;
  @IsInt() @IsPositive() quantity!: number;
  @IsOptional() @IsInt() @Min(0) bonusKzt = 0;
}
