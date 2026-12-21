import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { DeliveryCreateRequest } from './delivery-provider.js';
import { YandexDeliveryProvider } from './yandex-delivery-provider.js';

const request: DeliveryCreateRequest = {
  idempotencyKey: 'delivery:create:f1:1',
  orderNumber: 'f1',
  rations: 3,
  recipient: { name: 'Айгерим', phone: '+77011234567' },
  due: '2026-12-22T12:00:00.000Z',
  pickup: { coordinates: [71.42, 51.16], address: 'Астана, Кенесары, 1' },
  destination: {
    coordinates: [71.44, 51.14],
    address: 'Мангилик Ел, 10',
    apartment: '5',
    entrance: '2',
  },
  comment: 'Готовая еда',
};
const claim = (status: string, extra = {}) => ({
  id: 'claim-1',
  status,
  version: 1,
  updated_ts: '2026-12-22T12:00:00.000Z',
  ...extra,
});

describe('Yandex Delivery adapter', () => {
  let replies: Record<string, Array<[number, unknown]>>;
  let calls: Array<{ path: string; query: URLSearchParams; body: any }>;
  let provider: YandexDeliveryProvider;

  beforeEach(() => {
    vi.stubEnv('YANDEX_DELIVERY_API_TOKEN', 'token');
    vi.stubEnv('YANDEX_DELIVERY_API_URL', '');
    vi.stubEnv('YANDEX_DELIVERY_TAXI_CLASS', '');
    replies = {};
    calls = [];
    provider = new YandexDeliveryProvider();
    provider.estimatePollMs = 0;
    vi.stubGlobal('fetch', async (input: string, init: RequestInit) => {
      const url = new URL(input);
      const path = url.pathname.replace('/b2b/cargo/integration/v2/', '');
      calls.push({
        path,
        query: url.searchParams,
        body: init.body ? JSON.parse(String(init.body)) : undefined,
      });
      expect(init.headers).toMatchObject({ Authorization: 'Bearer token' });
      const queue = replies[path] ?? [];
      const next = queue.length > 1 ? queue.shift()! : queue[0]!;
      return new Response(JSON.stringify(next[1]), { status: next[0] });
    });
  });
  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
  });

  it('prices a route with longitude before latitude', async () => {
    replies['check-price'] = [
      [200, { price: '1250.50', currency_rules: { code: 'KZT' }, eta: 25 }],
    ];
    expect(await provider.calculateDelivery(request)).toMatchObject({
      price: 1250.5,
      currency: 'KZT',
      etaMinutes: 25,
    });
    expect(calls[0]!.body.route_points[1]).toEqual({
      id: 2,
      coordinates: [71.44, 51.14],
      fullname: 'Астана, Мангилик Ел, 10',
    });
  });

  it('waits for the estimate and accepts the claim once', async () => {
    replies['claims/create'] = [[200, claim('new')]];
    replies['claims/info'] = [
      [200, claim('estimating')],
      [200, claim('ready_for_approval', { version: 2 })],
      [200, claim('performer_lookup', { version: 3 })],
    ];
    replies['claims/accept'] = [[200, {}]];
    expect(await provider.createDelivery(request)).toMatchObject({
      providerReference: 'claim-1',
      status: 'performer_lookup',
      terminal: false,
    });
    expect(calls[0]!.query.get('request_id')).toBe(request.idempotencyKey);
    expect(calls[0]!.body.route_points[1]).toMatchObject({
      contact: { phone: '+77011234567' },
      address: { sflat: '5', porch: '2' },
    });
    const accepts = calls.filter((call) => call.path === 'claims/accept');
    expect(accepts.map((call) => call.body)).toEqual([{ version: 2 }]);
  });

  it('keeps the claim id when a later step fails, and accepts on poll', async () => {
    replies['claims/create'] = [[200, claim('new')]];
    replies['claims/info'] = [[500, {}]];
    const created = await provider.createDelivery(request);
    expect(created).toMatchObject({
      providerReference: 'claim-1',
      status: 'new',
    });
    expect(created.error).toBeTruthy();
    replies['claims/info'] = [
      [200, claim('ready_for_approval')],
      [200, claim('performer_lookup')],
    ];
    replies['claims/accept'] = [[200, {}]];
    expect((await provider.getStatus('claim-1')).status).toBe(
      'performer_lookup',
    );
  });

  it('marks an order without a courier as reorderable', async () => {
    replies['claims/info'] = [
      [
        200,
        claim('performer_not_found', { error_messages: [{ message: 'Нет' }] }),
      ],
    ];
    expect(await provider.getStatus('claim-1')).toMatchObject({
      terminal: true,
      reorderable: true,
      error: 'Нет',
    });
  });

  it('separates a refusal from an unknown outcome', async () => {
    replies['check-price'] = [[409, { code: 'x', message: 'Далеко' }]];
    await expect(provider.calculateDelivery(request)).rejects.toMatchObject({
      definitive: true,
      message: 'Яндекс Доставка: Далеко (x)',
    });
    replies['check-price'] = [[502, {}]];
    await expect(provider.calculateDelivery(request)).rejects.toMatchObject({
      definitive: false,
    });
    replies['check-price'] = [[401, {}]];
    await expect(provider.calculateDelivery(request)).rejects.toMatchObject({
      code: 'UNAUTHORIZED',
    });
  });

  it('reads courier, link and ETA of the destination', async () => {
    replies['claims/info'] = [
      [
        200,
        claim('performer_found', {
          performer_info: { courier_name: 'Нурлан', car_number: '001AAA01' },
          route_points: [
            { id: 10, type: 'source' },
            { id: 11, type: 'destination' },
          ],
        }),
      ],
    ];
    replies['driver-voiceforwarding'] = [
      [200, { phone: '+77070000000', ext: '0163' }],
    ];
    replies['claims/tracking-links'] = [
      [
        200,
        {
          route_points: [
            { type: 'source' },
            { type: 'destination', sharing_link: 'https://dostavka.yandex/1' },
          ],
        },
      ],
    ];
    replies['claims/points-eta'] = [[409, { code: 'no_performer_info' }]];
    expect(await provider.getCourier('claim-1')).toMatchObject({
      name: 'Нурлан',
      car: '001AAA01',
      phone: '+77070000000,0163',
    });
    expect(
      calls.find((call) => call.path === 'driver-voiceforwarding')!.body,
    ).toEqual({ claim_id: 'claim-1', point_id: 11 });
    expect(await provider.getTracking('claim-1')).toMatchObject({
      url: 'https://dostavka.yandex/1',
    });
    expect(await provider.getETA('claim-1')).toBeNull();
    // One claim lookup serves the whole poll.
    expect(calls.filter((call) => call.path === 'claims/info')).toHaveLength(1);
  });

  it('cancels with the current claim version', async () => {
    replies['claims/cancel-info'] = [
      [200, { cancel_state: 'paid', price: '500' }],
    ];
    replies['claims/info'] = [[200, claim('performer_found', { version: 4 })]];
    replies['claims/cancel'] = [[200, {}]];
    expect(await provider.getCancellation('claim-1')).toEqual({
      state: 'paid',
      price: 500,
    });
    await provider.cancelDelivery('claim-1', 'paid');
    expect(calls.find((call) => call.path === 'claims/cancel')!.body).toEqual({
      version: 4,
      cancel_state: 'paid',
    });
  });
});
