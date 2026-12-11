import { Body, Controller, Get, Post } from '@nestjs/common';
import { CurrentAuth, type AuthContext } from '../../common/auth-context.js';
import { RecurringAddonDto } from './loyalty.dto.js';
import { LoyaltyService } from './loyalty.service.js';

@Controller('loyalty')
export class LoyaltyController {
  constructor(private readonly loyalty: LoyaltyService) {}

  @Get('club')
  club(@CurrentAuth() auth: AuthContext) {
    return this.loyalty.clubDashboard(auth.userId);
  }

  @Post('addons/recurring-quote')
  recurringQuote(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: RecurringAddonDto,
  ) {
    return this.loyalty.recurringAddonQuote(auth.userId, dto);
  }

  @Get('addons')
  addons(@CurrentAuth() auth: AuthContext) {
    return this.loyalty.addonCatalog(auth.userId);
  }
}
