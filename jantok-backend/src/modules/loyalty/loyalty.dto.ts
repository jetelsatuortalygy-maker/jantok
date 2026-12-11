import {
  IsInt,
  IsArray,
  ArrayUnique,
  IsDateString,
  IsOptional,
  IsString,
  IsUrl,
  IsUUID,
  MaxLength,
  Min,
} from 'class-validator';
import { Type } from 'class-transformer';

export class RecurringAddonDto {
  @IsUUID() subscriptionId!: string;
  @IsUUID() addonId!: string;
  @IsUUID() participantId!: string;
  @IsOptional()
  @IsArray()
  @ArrayUnique()
  @IsDateString({}, { each: true })
  serviceDates?: string[];
  @Type(() => Number) @IsInt() @Min(1) quantityPerDay!: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) bonusKzt = 0;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) expectedCashKzt?: number;
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) expectedTotalKzt?: number;
  @IsOptional() @IsUrl({ require_tld: false }) returnUrl?: string;
  @IsString() @MaxLength(128) idempotencyKey!: string;
}

export class RecurringAddonRefundDto {
  @IsUUID() planId!: string;
  @Type(() => Number) @IsInt() @Min(1) units!: number;
  @IsString() @MaxLength(128) idempotencyKey!: string;
  @IsString() @MaxLength(500) reason!: string;
}
