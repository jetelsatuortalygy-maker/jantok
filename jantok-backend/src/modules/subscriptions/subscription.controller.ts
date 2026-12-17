import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { CurrentAuth, type AuthContext } from '../../common/auth-context.js';
import {
  CheckoutDto,
  ChangeCheckoutDto,
  CreateQuoteDto,
  AutoRenewDto,
  GuestChangeQuoteDto,
  MemberChangeQuoteDto,
  StandaloneAddonQuoteDto,
  PauseDto,
  ResumeDto,
  ResolveAddonDto,
  SkipDayDto,
} from './subscription.dto.js';
import { SubscriptionService } from './subscription.service.js';
import { PaymentService } from '../payments/payment.service.js';
import { FamilyAccessService } from '../family/family-access.service.js';

@Controller('subscriptions')
export class SubscriptionController {
  constructor(
    private readonly service: SubscriptionService,
    private readonly payments: PaymentService,
    private readonly family: FamilyAccessService,
  ) {}

  @Get('options')
  options() {
    return this.service.options();
  }

  @Post(':id/addons/:addonOrderId/resolve')
  resolveAddon(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Param('addonOrderId') addonOrderId: string,
    @Body() dto: ResolveAddonDto,
  ) {
    return this.service.resolveAddon(auth.userId, id, addonOrderId, dto);
  }

  @Post(':id/resume')
  resume(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: ResumeDto,
  ) {
    return this.service.resume(auth.userId, id, dto);
  }

  @Post('quotes')
  quote(@CurrentAuth() auth: AuthContext, @Body() dto: CreateQuoteDto) {
    return this.service.quote(auth.userId, dto);
  }

  @Post('checkout')
  checkout(@CurrentAuth() auth: AuthContext, @Body() dto: CheckoutDto) {
    return this.payments.checkout(auth.userId, dto);
  }

  @Get('current')
  async current(@CurrentAuth() auth: AuthContext) {
    const ownerId = await this.family.familyOwnerId(auth.userId);
    const current = await this.service.current(ownerId);
    if (!current) return {};
    if (ownerId === auth.userId) return current;
    // A co-adult follows the plan but never sees the owner's billing.
    const { renewalJobs: _renewalJobs, ...shared } = current;
    return shared;
  }

  @Post(':id/skip')
  skip(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: SkipDayDto,
  ) {
    return this.service.skip(auth.userId, id, dto);
  }

  @Post(':id/pauses')
  pause(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: PauseDto,
  ) {
    return this.service.pause(auth.userId, id, dto);
  }

  @Post(':id/member-quotes')
  memberQuote(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: MemberChangeQuoteDto,
  ) {
    return this.service.memberChangeQuote(auth.userId, id, dto);
  }

  @Post(':id/guest-quotes')
  guestQuote(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: GuestChangeQuoteDto,
  ) {
    return this.service.guestChangeQuote(auth.userId, id, dto);
  }

  @Post(':id/change-checkout')
  changeCheckout(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: ChangeCheckoutDto,
  ) {
    return this.service.changeCheckout(auth.userId, id, dto);
  }

  @Post(':id/auto-renew')
  autoRenew(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: AutoRenewDto,
  ) {
    return this.payments.configureAutoRenew(auth.userId, id, dto);
  }

  @Post(':id/cancel')
  async cancelAtPaidPeriodEnd(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
  ) {
    const result = await this.payments.configureAutoRenew(auth.userId, id, {
      enabled: false,
      termsAccepted: false,
    });
    return {
      subscriptionId: result.id,
      autoRenew: false,
      status: 'ACTIVE_UNTIL_PAID_PERIOD_END',
      effectiveAt: result.currentEndDate,
    };
  }

  @Post(':id/standalone-addon-quotes')
  standaloneAddonQuote(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: StandaloneAddonQuoteDto,
  ) {
    return this.service.standaloneAddonQuote(auth.userId, id, dto);
  }
}
