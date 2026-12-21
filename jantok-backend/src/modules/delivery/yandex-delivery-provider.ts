import { Injectable } from '@nestjs/common';
import {
  DeliveryProviderError,
  type CourierInfo,
  type DeliveryCancellation,
  type DeliveryCreateRequest,
  type DeliveryPoint,
  type DeliveryProvider,
  type DeliveryQuote,
  type EtaInfo,
  type ProviderDeliveryStatus,
  type TrackingInfo,
} from './delivery-provider.js';

type Claim = {
  id: string;
  status: string;
  version: number;
  updated_ts?: string;
  error_messages?: Array<{ code?: string; message?: string }>;
  pricing?: {
    currency?: string;
    final_price?: string;
    offer?: { price?: string; price_with_vat?: string | null };
  };
  performer_info?: {
    courier_name?: string;
    car_model?: string;
    car_number?: string;
  };
  route_points?: Array<{ id: number; type: string }>;
};

const SOURCE = 1;
const DESTINATION = 2;
/** One ration is a day of meals for one person. */
const RATION_WEIGHT_KG = 1.5;
const RATION_SIZE_M = { length: 0.3, width: 0.2, height: 0.2 };

/** The claim is over and no courier is coming. */
const unsuccessfulStatuses = new Set([
  'cancelled',
  'cancelled_with_payment',
  'cancelled_by_taxi',
  'cancelled_with_items_on_hands',
  'estimating_failed',
  'performer_not_found',
  'failed',
]);
const terminalStatuses = new Set([
  ...unsuccessfulStatuses,
  'delivered_finish',
  'returned_finish',
]);
/** Statuses with an assigned courier: phone, position and ETA are available. */
const courierStatuses = new Set([
  'performer_found',
  'pickup_arrived',
  'ready_for_pickup_confirmation',
  'pickuped',
  'delivery_arrived',
  'ready_for_delivery_confirmation',
]);

/**
 * Yandex Delivery express API (claims v2).
 * https://yandex.ru/support/delivery-profile/ru/api/express/quickstart
 *
 * Outside Russia the flow is check-price, claims/create, claims/info,
 * claims/accept. The courier search, and the charge, start only at accept.
 */
@Injectable()
export class YandexDeliveryProvider implements DeliveryProvider {
  readonly name = 'YANDEX_DELIVERY';
  readonly manualDispatchByDefault = true;
  /** Waits for the price estimate inside createDelivery. */
  estimatePollMs = 1000;
  estimatePollAttempts = 10;
  private readonly claims = new Map<string, { at: number; claim: Claim }>();

  async calculateDelivery(
    request: DeliveryCreateRequest,
  ): Promise<DeliveryQuote> {
    const result = await this.request<{
      price: string;
      currency_rules?: { code?: string };
      distance_meters?: number;
      eta?: number;
    }>('POST', 'check-price', {
      body: {
        items: [
          {
            quantity: request.rations,
            size: RATION_SIZE_M,
            weight: RATION_WEIGHT_KG,
            pickup_point: SOURCE,
            dropoff_point: DESTINATION,
          },
        ],
        route_points: [
          this.pricePoint(SOURCE, request.pickup),
          this.pricePoint(DESTINATION, request.destination),
        ],
        requirements: { taxi_class: this.taxiClass() },
      },
    });
    return {
      currency: result.currency_rules?.code ?? 'KZT',
      price: Number(result.price),
      etaMinutes: result.eta,
      distanceMeters: result.distance_meters,
    };
  }

  async createDelivery(
    request: DeliveryCreateRequest,
  ): Promise<ProviderDeliveryStatus> {
    // The same request_id returns the same claim, so a retry after a timeout
    // never orders a second courier.
    let claim = await this.request<Claim>('POST', 'claims/create', {
      query: { request_id: request.idempotencyKey },
      body: this.claimBody(request),
    });
    // From here the claim exists: later failures must not lose its id.
    // getStatus() accepts it on the next poll if the estimate is still pending.
    let error: string | undefined;
    try {
      for (
        let attempt = 0;
        attempt < this.estimatePollAttempts &&
        ['new', 'estimating'].includes(claim.status);
        attempt += 1
      ) {
        await new Promise((resolve) =>
          setTimeout(resolve, this.estimatePollMs),
        );
        claim = await this.claimInfo(claim.id);
      }
      claim = await this.acceptIfReady(claim);
    } catch (caught) {
      if (!(caught instanceof DeliveryProviderError)) throw caught;
      error = caught.message;
    }
    const status = this.toStatus(claim);
    return { ...status, error: status.error ?? error };
  }

  async getStatus(providerReference: string): Promise<ProviderDeliveryStatus> {
    const claim = await this.claimInfo(providerReference);
    return this.toStatus(await this.acceptIfReady(claim));
  }

  async getCancellation(
    providerReference: string,
  ): Promise<DeliveryCancellation> {
    const info = await this.request<{
      cancel_state: 'free' | 'paid' | 'unavailable';
      price?: string;
      price_with_vat?: string | null;
    }>('POST', 'claims/cancel-info', {
      query: { claim_id: providerReference },
    });
    const price = Number(info.price_with_vat ?? info.price);
    return {
      state: info.cancel_state,
      price: info.cancel_state === 'paid' && price ? price : undefined,
    };
  }

  async cancelDelivery(providerReference: string, state: 'free' | 'paid') {
    const { version } = await this.claimInfo(providerReference);
    await this.request('POST', 'claims/cancel', {
      query: { claim_id: providerReference },
      body: { version, cancel_state: state },
    });
    return this.toStatus(await this.claimInfo(providerReference));
  }

  async getCourier(providerReference: string): Promise<CourierInfo | null> {
    const claim = await this.recentClaim(providerReference);
    if (!courierStatuses.has(claim.status)) return null;
    const performer = claim.performer_info;
    const point = claim.route_points?.find(
      (item) => item.type === 'destination',
    );
    const contact = point
      ? await this.optional<{ phone: string; ext?: string }>(
          'POST',
          'driver-voiceforwarding',
          { body: { claim_id: providerReference, point_id: point.id } },
        )
      : null;
    if (!performer && !contact) return null;
    return {
      name: performer?.courier_name,
      car:
        [performer?.car_model, performer?.car_number]
          .filter(Boolean)
          .join(' ') || undefined,
      // A comma is a dialer pause before the extension.
      phone: contact
        ? [contact.phone, contact.ext].filter(Boolean).join(',')
        : undefined,
      updatedAt: new Date().toISOString(),
    };
  }

  async getTracking(providerReference: string): Promise<TrackingInfo | null> {
    const claim = await this.recentClaim(providerReference);
    if (!courierStatuses.has(claim.status)) return null;
    const result = await this.optional<{
      route_points?: Array<{ type: string; sharing_link?: string }>;
    }>('GET', 'claims/tracking-links', {
      query: { claim_id: providerReference },
    });
    const url = result?.route_points?.find(
      (point) => point.type === 'destination',
    )?.sharing_link;
    return url?.startsWith('https://')
      ? { url, updatedAt: new Date().toISOString() }
      : null;
  }

  async getETA(providerReference: string): Promise<EtaInfo | null> {
    const claim = await this.recentClaim(providerReference);
    if (!courierStatuses.has(claim.status)) return null;
    const result = await this.optional<{
      route_points?: Array<{
        type: string;
        visited_at?: { expected?: string };
      }>;
    }>('POST', 'claims/points-eta', { query: { claim_id: providerReference } });
    const eta = result?.route_points?.find(
      (point) => point.type === 'destination',
    )?.visited_at?.expected;
    return eta ? { eta, updatedAt: new Date().toISOString() } : null;
  }

  private taxiClass() {
    return process.env.YANDEX_DELIVERY_TAXI_CLASS || 'express';
  }

  /** Yandex wants "city, street, building" without the flat. */
  private fullname(point: DeliveryPoint) {
    return /астана|нур-?султан/i.test(point.address)
      ? point.address
      : `Астана, ${point.address}`;
  }

  private pricePoint(id: number, point: DeliveryPoint) {
    return {
      id,
      coordinates: point.coordinates,
      fullname: this.fullname(point),
    };
  }

  private claimBody(request: DeliveryCreateRequest) {
    const { pickup, destination } = request;
    const sender = {
      name: process.env.YANDEX_DELIVERY_SOURCE_NAME ?? '',
      phone: process.env.YANDEX_DELIVERY_SOURCE_PHONE ?? '',
    };
    return {
      items: [
        {
          title: 'Рацион питания на день',
          extra_id: request.orderNumber,
          quantity: request.rations,
          size: RATION_SIZE_M,
          weight: RATION_WEIGHT_KG,
          cost_value: String(
            Number(process.env.YANDEX_DELIVERY_RATION_COST_KZT || 2500),
          ),
          cost_currency: 'KZT',
          pickup_point: SOURCE,
          dropoff_point: DESTINATION,
        },
      ],
      route_points: [
        {
          point_id: SOURCE,
          visit_order: 1,
          type: 'source',
          skip_confirmation: true,
          contact: {
            ...sender,
            email: process.env.YANDEX_DELIVERY_SOURCE_EMAIL,
          },
          address: {
            fullname: this.fullname(pickup),
            coordinates: pickup.coordinates,
            comment: `Заказ ${request.orderNumber}`,
          },
        },
        {
          point_id: DESTINATION,
          visit_order: 2,
          type: 'destination',
          skip_confirmation: true,
          external_order_id: request.orderNumber,
          contact: request.recipient,
          address: {
            fullname: this.fullname(destination),
            coordinates: destination.coordinates,
            porch: destination.entrance,
            sfloor: destination.floor,
            sflat: destination.apartment,
            door_code: destination.intercom,
            comment: destination.instructions,
          },
        },
      ],
      client_requirements: { taxi_class: this.taxiClass() },
      emergency_contact: sender,
      comment: request.comment,
    };
  }

  private async acceptIfReady(claim: Claim): Promise<Claim> {
    if (claim.status !== 'ready_for_approval') return claim;
    await this.request('POST', 'claims/accept', {
      query: { claim_id: claim.id },
      body: { version: claim.version },
    });
    return this.claimInfo(claim.id);
  }

  private async claimInfo(id: string) {
    const claim = await this.request<Claim>('POST', 'claims/info', {
      query: { claim_id: id },
    });
    const now = Date.now();
    for (const [key, value] of this.claims)
      if (now - value.at > 30_000) this.claims.delete(key);
    this.claims.set(id, { at: now, claim });
    return claim;
  }

  /** One poll asks for courier, link and ETA; they share the claim lookup. */
  private async recentClaim(id: string) {
    const cached = this.claims.get(id);
    return cached && Date.now() - cached.at < 30_000
      ? cached.claim
      : this.claimInfo(id);
  }

  private toStatus(claim: Claim): ProviderDeliveryStatus {
    const price =
      claim.pricing?.final_price ??
      claim.pricing?.offer?.price_with_vat ??
      claim.pricing?.offer?.price;
    return {
      providerReference: claim.id,
      status: claim.status,
      updatedAt: claim.updated_ts ?? new Date().toISOString(),
      terminal: terminalStatuses.has(claim.status),
      reorderable: unsuccessfulStatuses.has(claim.status),
      error:
        claim.error_messages
          ?.map((item) => item.message ?? item.code)
          .filter(Boolean)
          .join('; ') || undefined,
      raw: {
        version: claim.version,
        price: price ? Number(price) : undefined,
        currency: claim.pricing?.currency,
      },
    };
  }

  /** Details Yandex may not have yet: absence is not an error. */
  private async optional<T>(
    method: 'GET' | 'POST',
    path: string,
    options: { query?: Record<string, string>; body?: unknown },
  ): Promise<T | null> {
    try {
      return await this.request<T>(method, path, options);
    } catch (error) {
      if (error instanceof DeliveryProviderError) return null;
      throw error;
    }
  }

  private async request<T>(
    method: 'GET' | 'POST',
    path: string,
    options: { query?: Record<string, string>; body?: unknown } = {},
  ): Promise<T> {
    const base =
      process.env.YANDEX_DELIVERY_API_URL || 'https://b2b.taxi.yandex.net';
    const query = options.query ? `?${new URLSearchParams(options.query)}` : '';
    let response: Response;
    let body: { code?: string; message?: string } | undefined;
    try {
      response = await fetch(
        `${base.replace(/\/$/, '')}/b2b/cargo/integration/v2/${path}${query}`,
        {
          method,
          headers: {
            Authorization: `Bearer ${process.env.YANDEX_DELIVERY_API_TOKEN}`,
            'Accept-Language': 'ru',
            'Content-Type': 'application/json',
          },
          ...(method === 'POST'
            ? { body: JSON.stringify(options.body ?? {}) }
            : {}),
          signal: AbortSignal.timeout(15_000),
        },
      );
      const text = await response.text();
      body = text ? JSON.parse(text) : undefined;
    } catch {
      throw new DeliveryProviderError(
        'Яндекс Доставка не ответила. Повторите попытку.',
        'NETWORK',
        false,
      );
    }
    if (!response.ok) {
      if ([401, 403].includes(response.status))
        throw new DeliveryProviderError(
          'Яндекс Доставка не приняла токен. Проверьте YANDEX_DELIVERY_API_TOKEN.',
          'UNAUTHORIZED',
          true,
        );
      throw new DeliveryProviderError(
        `Яндекс Доставка: ${body?.message ?? 'ошибка запроса'} (${body?.code ?? response.status})`,
        body?.code ?? String(response.status),
        response.status < 500 && response.status !== 429,
      );
    }
    return body as T;
  }
}
