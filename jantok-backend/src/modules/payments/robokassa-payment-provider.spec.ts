import { createHash } from 'node:crypto';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { RobokassaPaymentProvider } from './robokassa-payment-provider.js';

const md5 = (value: string) => createHash('md5').update(value).digest('hex');
const invoice = { id: 42, idempotencyKey: 'payment:1', amountKzt: 70_000 };
const operationXml = (code: number, state?: number) =>
  `<?xml version="1.0"?><OperationStateResponse><Result><Code>${code}</Code></Result>${
    state
      ? `<State><Code>${state}</Code></State><Info><OutSum>70000.00</OutSum></Info>`
      : ''
  }</OperationStateResponse>`;

describe('RobokassaPaymentProvider', () => {
  const provider = new RobokassaPaymentProvider({
    paymentInvoice: {
      upsert: vi.fn().mockResolvedValue(invoice),
      findUniqueOrThrow: vi.fn().mockResolvedValue(invoice),
    },
  } as never);

  beforeEach(() => {
    vi.stubEnv('ROBOKASSA_MERCHANT_LOGIN', 'jantok');
    vi.stubEnv('ROBOKASSA_PASSWORD_1', 'first');
    vi.stubEnv('ROBOKASSA_PASSWORD_2', 'second');
    vi.stubEnv('ROBOKASSA_TEST_MODE', 'false');
  });
  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
  });

  const answer = (xml: string) =>
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(xml)));

  it('signs the payment link with password 1', async () => {
    const payment = await provider.createPayment({
      idempotencyKey: 'payment:1',
      purchaseId: 'p',
      amountKzt: 70_000,
      saveMethod: false,
    });
    const url = new URL(payment.checkoutUrl!);
    expect(payment.status).toBe('REQUIRES_ACTION');
    expect(url.origin + url.pathname).toBe(
      'https://auth.robokassa.kz/Merchant/Index.aspx',
    );
    expect(url.searchParams.get('OutSum')).toBe('70000.00');
    expect(url.searchParams.get('SignatureValue')).toBe(
      md5('jantok:70000.00:42:first'),
    );
    expect(url.searchParams.has('IsTest')).toBe(false);
    expect(payment.checkoutUrl).not.toContain('first');
  });

  it('accepts a ResultURL call signed with password 2 only', () => {
    const body = 'OutSum=70000.000000&InvId=42';
    const event = provider.verifyWebhook(
      body,
      md5('70000.000000:42:second').toUpperCase(),
    );
    expect(event.payment).toMatchObject({
      operationId: 'robokassa:42',
      status: 'CAPTURED',
      amountKzt: 70_000,
    });
    expect(() =>
      provider.verifyWebhook(body, md5('70000.000000:42:first')),
    ).toThrow();
    expect(() =>
      provider.verifyWebhook(
        'OutSum=1.00&InvId=42',
        md5('70000.000000:42:second'),
      ),
    ).toThrow();
    expect(() => provider.verifyWebhook('', '')).toThrow();
  });

  it.each([
    [operationXml(3), 'REQUIRES_ACTION'],
    [operationXml(0, 5), 'REQUIRES_ACTION'],
    [operationXml(0, 50), 'PENDING'],
    [operationXml(0, 10), 'CANCELLED'],
    [operationXml(0, 100), 'CAPTURED'],
  ])('reads the operation state %#', async (xml, status) => {
    answer(xml);
    const payment = await provider.getPayment('robokassa:42');
    expect(payment.status).toBe(status);
    expect(Boolean(payment.checkoutUrl)).toBe(status === 'REQUIRES_ACTION');
  });

  it('does not guess when Robokassa rejects the request', async () => {
    answer(operationXml(1));
    await expect(provider.getPayment('robokassa:42')).rejects.toThrow('code 1');
  });

  it('leaves refunds to staff', async () => {
    const refund = await provider.refund({
      idempotencyKey: 'refund:1',
      operationId: 'robokassa:42',
      amountKzt: 100,
    });
    expect(refund).toMatchObject({ status: 'PENDING', manual: true });
  });
});
