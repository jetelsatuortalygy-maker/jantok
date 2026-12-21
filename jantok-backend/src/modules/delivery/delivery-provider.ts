export type DeliveryPoint = {
  /** Without a point the provider finds the address by its text. */
  coordinates?: [longitude: number, latitude: number];
  address: string;
  entrance?: string;
  floor?: string;
  apartment?: string;
  intercom?: string;
  instructions?: string;
};

/** Saved with every address until the app lets customers pick a map point. */
const PLACEHOLDER_POINT = { latitude: 51.1282, longitude: 71.4304 };

export function isPlaceholderPoint(longitude: number, latitude: number) {
  return (
    longitude === PLACEHOLDER_POINT.longitude &&
    latitude === PLACEHOLDER_POINT.latitude
  );
}

export type DeliveryQuote = {
  currency: string;
  price: number;
  etaMinutes?: number;
  distanceMeters?: number;
};

export type DeliveryCreateRequest = {
  idempotencyKey: string;
  /** Short number shared with the courier and the kitchen. */
  orderNumber: string;
  /** People fed by this delivery: one ration each. */
  rations: number;
  recipient: { name: string; phone: string };
  due: string;
  pickup: DeliveryPoint;
  destination: DeliveryPoint;
  comment: string;
};

export type ProviderDeliveryStatus = {
  providerReference: string;
  status: string;
  updatedAt: string;
  terminal: boolean;
  /** The provider dropped the order; staff may call another courier. */
  reorderable?: boolean;
  error?: string;
  raw?: Record<string, unknown>;
};

export type DeliveryCancellation = {
  state: 'free' | 'paid' | 'unavailable';
  price?: number;
};

export type CourierInfo = {
  name?: string;
  car?: string;
  phone?: string;
  latitude?: number;
  longitude?: number;
  updatedAt: string;
};

export type TrackingInfo = {
  url?: string;
  latitude?: number;
  longitude?: number;
  updatedAt: string;
};

export type EtaInfo = { eta?: string; updatedAt: string };

export class DeliveryProviderError extends Error {
  constructor(
    /** Shown to staff, in Russian. */
    message: string,
    readonly code: string,
    /** The provider refused the request; false when the outcome is unknown. */
    readonly definitive: boolean,
  ) {
    super(message);
  }
}

/**
 * Provider boundary. createDelivery() must reuse idempotencyKey, so that a
 * retry after a timeout never orders a second courier.
 */
export interface DeliveryProvider {
  readonly name: string;
  /** Real couriers cost money: staff order them unless auto-dispatch is on. */
  readonly manualDispatchByDefault: boolean;
  calculateDelivery(request: DeliveryCreateRequest): Promise<DeliveryQuote>;
  createDelivery(
    request: DeliveryCreateRequest,
  ): Promise<ProviderDeliveryStatus>;
  getCancellation(providerReference: string): Promise<DeliveryCancellation>;
  cancelDelivery(
    providerReference: string,
    state: 'free' | 'paid',
  ): Promise<ProviderDeliveryStatus>;
  getStatus(providerReference: string): Promise<ProviderDeliveryStatus>;
  getCourier(providerReference: string): Promise<CourierInfo | null>;
  getTracking(providerReference: string): Promise<TrackingInfo | null>;
  getETA(providerReference: string): Promise<EtaInfo | null>;
}

export const DELIVERY_PROVIDER = Symbol('DELIVERY_PROVIDER');
