import { createHash, timingSafeEqual } from 'node:crypto';
import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service.js';
import type {
  PaymentProvider,
  ProviderPayment,
  ProviderPaymentStatus,
  ProviderRefund,
  VerifiedProviderEvent,
} from './payment-provider.js';

const API_URL = 'https://auth.robokassa.kz/Merchant';
const LINK_LIFETIME_MS = 60 * 60_000;
const REQUEST_TIMEOUT_MS = 10_000;

/**
 * Operation states of OpStateExt. An operation the customer opened but did not
 * confirm (5) can still be paid by the same link, so it is not "in progress".
 */
const STATES: Record<string, ProviderPaymentStatus> = {
  '5': 'REQUIRES_ACTION',
  '10': 'CANCELLED',
  '20': 'PENDING',
  '50': 'PENDING',
  '60': 'CANCELLED',
  '80': 'PENDING',
  '100': 'CAPTURED',
};

/** Hosted payment page of Robokassa Kazakhstan: https://docs.robokassa.kz */
@Injectable()
export class RobokassaPaymentProvider implements PaymentProvider {
  readonly code = 'ROBOKASSA';

  constructor(private readonly prisma: PrismaService) {}

  async createPayment(input: {
    idempotencyKey: string;
    purchaseId: string;
    amountKzt: number;
    saveMethod: boolean;
  }): Promise<ProviderPayment> {
    const invoice = await this.prisma.paymentInvoice.upsert({
      where: { idempotencyKey: input.idempotencyKey },
      create: {
        idempotencyKey: input.idempotencyKey,
        amountKzt: input.amountKzt,
      },
      update: {},
    });
    return this.awaitingCustomer(invoice);
  }

  async getPayment(operationId: string): Promise<ProviderPayment> {
    const invoice = await this.prisma.paymentInvoice.findUniqueOrThrow({
      where: { id: this.invoiceId(operationId) },
    });
    const url = new URL(`${this.apiUrl()}/WebService/Service.asmx/OpStateExt`);
    url.search = new URLSearchParams({
      MerchantLogin: this.login(),
      InvoiceID: String(invoice.id),
      Signature: this.hash(this.login(), invoice.id, this.password(2)),
    }).toString();
    const response = await fetch(url, {
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    });
    if (!response.ok)
      throw new Error(`Robokassa answered with HTTP ${response.status}`);
    const xml = await response.text();
    const result = xml.match(/<Result>\s*<Code>(\d+)<\/Code>/)?.[1];
    // 3: the customer has not reached the payment form yet.
    if (result === '3') return this.awaitingCustomer(invoice);
    if (result !== '0')
      throw new Error(`Robokassa state request failed: code ${result}`);
    const state = xml.match(/<State>\s*<Code>(\d+)<\/Code>/)?.[1] ?? '';
    const status = STATES[state] ?? 'UNKNOWN';
    if (status === 'REQUIRES_ACTION') return this.awaitingCustomer(invoice);
    return {
      operationId,
      status,
      amountKzt: Number(xml.match(/<OutSum>([\d.]+)<\/OutSum>/)?.[1]),
      occurredAt: new Date(),
      safeSnapshot: { invoiceId: invoice.id, state },
    };
  }

  /** The Kazakhstan API has no refund call: staff do it in the cabinet. */
  async refund(input: {
    idempotencyKey: string;
    operationId: string;
    amountKzt: number;
  }): Promise<ProviderRefund> {
    return {
      refundId: `manual:${createHash('sha256').update(input.idempotencyKey).digest('hex').slice(0, 32)}`,
      status: 'PENDING',
      manual: true,
      occurredAt: new Date(),
      safeSnapshot: {
        manual: true,
        invoiceId: this.invoiceId(input.operationId),
        amountKzt: input.amountKzt,
      },
    };
  }

  /** `rawBody` is the form-encoded ResultURL request. */
  verifyWebhook(rawBody: string, signature: string): VerifiedProviderEvent {
    const fields = new URLSearchParams(rawBody);
    const outSum = fields.get('OutSum') ?? '';
    const invoiceId = fields.get('InvId') ?? '';
    const custom = [...fields.entries()]
      .filter(([name]) => /^shp_/i.test(name))
      .sort(([a], [b]) => (a < b ? -1 : 1))
      .map(([name, value]) => `${name}=${value}`);
    const expected = Buffer.from(
      this.hash(outSum, invoiceId, this.password(2), ...custom),
    );
    const received = Buffer.from(signature.toLowerCase());
    if (
      !/^\d+$/.test(invoiceId) ||
      !/^\d+(\.\d+)?$/.test(outSum) ||
      expected.length !== received.length ||
      !timingSafeEqual(expected, received)
    )
      throw new UnauthorizedException({
        code: 'INVALID_WEBHOOK_SIGNATURE',
        message: 'Webhook signature is invalid',
      });
    const operationId = `robokassa:${invoiceId}`;
    const occurredAt = new Date();
    const safeSnapshot = {
      invoiceId: Number(invoiceId),
      outSum,
      fee: fields.get('Fee'),
      paymentMethod: fields.get('PaymentMethod'),
      test: this.testMode(),
    };
    return {
      eventId: `${operationId}:paid:${outSum}`,
      eventType: 'payment.updated',
      operationId,
      occurredAt,
      safePayload: safeSnapshot,
      payment: {
        operationId,
        status: 'CAPTURED',
        amountKzt: Number(outSum),
        occurredAt,
        safeSnapshot,
      },
    };
  }

  private awaitingCustomer(invoice: {
    id: number;
    amountKzt: number;
  }): ProviderPayment {
    const outSum = invoice.amountKzt.toFixed(2);
    const params = new URLSearchParams({
      MerchantLogin: this.login(),
      OutSum: outSum,
      InvId: String(invoice.id),
      Description: `Заказ JanTok, счёт ${invoice.id}`,
      SignatureValue: this.hash(
        this.login(),
        outSum,
        invoice.id,
        this.password(1),
      ),
      Culture: 'ru',
      Encoding: 'utf-8',
      ExpirationDate: astanaTime(new Date(Date.now() + LINK_LIFETIME_MS)),
    });
    if (this.testMode()) params.set('IsTest', '1');
    return {
      operationId: `robokassa:${invoice.id}`,
      status: 'REQUIRES_ACTION',
      amountKzt: invoice.amountKzt,
      checkoutUrl: `${this.apiUrl()}/Index.aspx?${params}`,
      occurredAt: new Date(),
      safeSnapshot: { invoiceId: invoice.id, test: this.testMode() },
    };
  }

  private invoiceId(operationId: string) {
    return Number(operationId.replace(/^robokassa:/, ''));
  }

  private hash(...parts: Array<string | number>) {
    return createHash(process.env.ROBOKASSA_HASH_ALGORITHM || 'md5')
      .update(parts.join(':'))
      .digest('hex');
  }

  private apiUrl() {
    return (process.env.ROBOKASSA_API_URL || API_URL).replace(/\/$/, '');
  }

  private login() {
    return process.env.ROBOKASSA_MERCHANT_LOGIN ?? '';
  }

  private password(number: 1 | 2) {
    return process.env[`ROBOKASSA_PASSWORD_${number}`] ?? '';
  }

  private testMode() {
    return process.env.ROBOKASSA_TEST_MODE === 'true';
  }
}

/** Local time without an offset, the only format the payment page accepts. */
function astanaTime(value: Date) {
  return new Date(value.getTime() + 5 * 3_600_000).toISOString().slice(0, 16);
}
