import { IsBoolean, IsOptional, IsUrl, MaxLength } from 'class-validator';

export class CancelCourierDto {
  /** Staff saw the price and agreed to a paid cancellation. */
  @IsOptional() @IsBoolean() acceptPaid?: boolean;
}

export class CourierLinkDto {
  @IsUrl({ protocols: ['https'], require_protocol: true })
  @MaxLength(1000)
  url!: string;
}
