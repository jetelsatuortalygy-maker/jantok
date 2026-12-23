import {
  Body,
  Controller,
  Get,
  Header,
  Headers,
  HttpCode,
  NotFoundException,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Req,
  UnprocessableEntityException,
  UseGuards,
  type RawBodyRequest,
} from '@nestjs/common';
import type { Request } from 'express';
import {
  CurrentAuth,
  Public,
  type AuthContext,
} from '../../common/auth-context.js';
import {
  PermissionsGuard,
  RequirePermission,
} from '../admin/permissions.guard.js';
import {
  AdminRefundDto,
  ConfirmPaidQuoteDto,
  ConfirmRefundDto,
  PaymentCheckoutDto,
  RefundRequestDto,
  RegisterReceiptDto,
} from './payment.dto.js';
import { PaymentService } from './payment.service.js';
import {
  RecurringAddonDto,
  RecurringAddonRefundDto,
} from '../loyalty/loyalty.dto.js';

@Controller('payments')
export class PaymentController {
  constructor(private readonly payments: PaymentService) {}

  @Post('checkout')
  checkout(@CurrentAuth() auth: AuthContext, @Body() dto: PaymentCheckoutDto) {
    return this.payments.checkout(auth.userId, dto);
  }

  @Get('history')
  history(@CurrentAuth() auth: AuthContext) {
    return this.payments.paymentHistory(auth.userId);
  }

  @Get('methods')
  methods(@CurrentAuth() auth: AuthContext) {
    return this.payments.paymentMethods(auth.userId);
  }

  @Post('refunds')
  refund(@CurrentAuth() auth: AuthContext, @Body() dto: RefundRequestDto) {
    if (
      dto.simulationNow &&
      !['local', 'test'].includes(process.env.APP_ENV ?? '')
    )
      throw new NotFoundException();
    return this.payments.requestRefund(
      auth.userId,
      dto,
      dto.simulationNow ? new Date(dto.simulationNow) : undefined,
    );
  }

  @Post('addons/recurring')
  recurringAddon(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: RecurringAddonDto,
  ) {
    return this.payments.checkoutRecurringAddon(auth.userId, dto);
  }

  @Post('addons/refunds')
  recurringAddonRefund(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: RecurringAddonRefundDto,
  ) {
    return this.payments.refundRecurringAddon(auth.userId, dto);
  }

  @Post('return/:purchaseId')
  async checkoutReturn(
    @CurrentAuth() auth: AuthContext,
    @Param('purchaseId') purchaseId: string,
  ) {
    const history = await this.payments.paymentHistory(auth.userId);
    const purchase = history.find((item) => item.id === purchaseId);
    if (!purchase) return { found: false };
    return {
      found: true,
      purchaseId,
      status: purchase.status,
      message:
        'The return link reports current server state and never confirms payment.',
    };
  }

  @Public()
  @Post('webhooks/local-simulator')
  webhook(
    @Req() request: RawBodyRequest<Request>,
    @Body() body: Record<string, unknown>,
    @Headers('x-simulator-signature') signature = '',
  ) {
    if (
      !['local', 'test'].includes(process.env.APP_ENV ?? 'local') ||
      (process.env.PAYMENT_PROVIDER_MODE ?? 'local') !== 'local'
    )
      throw new NotFoundException({
        code: 'ROUTE_NOT_AVAILABLE',
        message: 'Local payment simulator is unavailable',
      });
    // The signature covers the exact bytes the provider sent.
    const rawBody = request.rawBody?.toString('utf8') ?? JSON.stringify(body);
    return this.payments.handleWebhook(rawBody, signature);
  }

  /** Robokassa calls this ResultURL after a successful payment (GET or POST). */
  @Public()
  @Post('webhooks/robokassa')
  @HttpCode(200)
  @Header('content-type', 'text/plain; charset=utf-8')
  robokassa(@Body() body: Record<string, unknown>) {
    return this.robokassaResult(body);
  }

  @Public()
  @Get('webhooks/robokassa')
  @Header('content-type', 'text/plain; charset=utf-8')
  robokassaGet(@Query() query: Record<string, unknown>) {
    return this.robokassaResult(query);
  }

  private async robokassaResult(input: Record<string, unknown>) {
    if (process.env.PAYMENT_PROVIDER_MODE !== 'robokassa')
      throw new NotFoundException({
        code: 'ROUTE_NOT_AVAILABLE',
        message: 'Robokassa is not enabled',
      });
    const fields = Object.fromEntries(
      Object.entries(input ?? {}).filter(
        (entry): entry is [string, string] => typeof entry[1] === 'string',
      ),
    );
    const result = await this.payments.handleWebhook(
      new URLSearchParams(fields).toString(),
      fields.SignatureValue ?? '',
    );
    // Anything but OK<InvId> tells Robokassa that the shop missed the payment.
    if ('rejected' in result)
      throw new UnprocessableEntityException({
        code: 'PAYMENT_NOT_MATCHED',
        message: 'The payment does not match an invoice of this shop',
      });
    return `OK${fields.InvId}`;
  }
}

@Controller('staff/payments')
@UseGuards(PermissionsGuard)
export class StaffPaymentController {
  constructor(private readonly payments: PaymentService) {}

  @Post('refunds')
  @RequirePermission('refund.manage')
  refund(@CurrentAuth() auth: AuthContext, @Body() dto: AdminRefundDto) {
    return this.payments.adminRefund(auth.userId, dto);
  }

  @Post('refunds/:refundId/confirm')
  @RequirePermission('refund.manage')
  confirmRefund(
    @CurrentAuth() auth: AuthContext,
    @Param('refundId', ParseUUIDPipe) refundId: string,
    @Body() dto: ConfirmRefundDto,
  ) {
    return this.payments.confirmManualRefund(auth.userId, refundId, dto);
  }

  @Post('quotes/:quoteId/confirm')
  @RequirePermission('subscriptions.create')
  confirmPaidQuote(
    @CurrentAuth() auth: AuthContext,
    @Param('quoteId', ParseUUIDPipe) quoteId: string,
    @Body() dto: ConfirmPaidQuoteDto,
  ) {
    return this.payments.confirmPaidQuote(auth.userId, quoteId, dto);
  }

  @Post('receipts/register')
  @RequirePermission('fiscalization.manage')
  receipt(@CurrentAuth() auth: AuthContext, @Body() dto: RegisterReceiptDto) {
    return this.payments.registerReceipt(auth.userId, dto);
  }
}
