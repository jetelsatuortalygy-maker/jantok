import {
  BadGatewayException,
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  DailyFulfillmentStatus,
  DeliveryAttemptStatus,
  DeliveryJobStatus,
  Prisma,
} from '@prisma/client';
import { PrismaService } from '../../database/prisma.service.js';
import {
  DELIVERY_PROVIDER,
  DeliveryProviderError,
  type DeliveryCancellation,
  type DeliveryProvider,
} from './delivery-provider.js';
import {
  beforePickup,
  DeliveryService,
  MANUAL_DELIVERY,
} from './delivery.service.js';

const courierInclude = {
  deliveryAttempts: { orderBy: { attemptNumber: 'desc' } },
  deliveryJob: true,
} satisfies Prisma.DailyFulfillmentInclude;
type LoadedFulfillment = Prisma.DailyFulfillmentGetPayload<{
  include: typeof courierInclude;
}>;

/** Staff commands: price, order, cancel, or paste a courier link. */
@Injectable()
export class CourierService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly deliveries: DeliveryService,
    @Inject(DELIVERY_PROVIDER) private readonly provider: DeliveryProvider,
  ) {}

  async state(id: string) {
    const fulfillment = await this.load(id);
    const attempt = fulfillment.deliveryAttempts[0];
    const response = attempt?.responseSnapshot as {
      price?: number;
      currency?: string;
      error?: string;
    } | null;
    return {
      provider: this.provider.name,
      autoDispatch: this.deliveries.autoDispatch(),
      status: fulfillment.status,
      version: fulfillment.version,
      attempt: attempt
        ? {
            number: attempt.attemptNumber,
            provider: attempt.provider,
            reference: attempt.providerReference,
            status: attempt.status,
            providerStatus: attempt.providerStatus,
            active: !attempt.terminalAt,
            courier: attempt.courierSnapshot,
            tracking: attempt.trackingSnapshot,
            eta: attempt.etaSnapshot,
            price: response?.price,
            currency: response?.currency,
            error: response?.error,
          }
        : null,
      orderError: fulfillment.deliveryJob?.lastError ?? null,
    };
  }

  quote(id: string) {
    return this.staffErrors(() => this.deliveries.quote(id));
  }

  async order(id: string, actorUserId: string) {
    await this.deliveries.dispatchNow(id, actorUserId);
    return this.state(id);
  }

  /** What cancelling would cost right now. */
  async cancellation(id: string) {
    return this.cancellationOf(this.cancellable(await this.load(id)));
  }

  async cancel(id: string, actorUserId: string, acceptPaid: boolean) {
    const fulfillment = await this.load(id);
    const attempt = this.cancellable(fulfillment);
    const cancellation = await this.cancellationOf(attempt);
    if (cancellation.state === 'unavailable')
      throw new ConflictException({
        code: 'COURIER_CANNOT_BE_CANCELLED',
        message: 'Яндекс Доставка уже не разрешает отмену.',
      });
    if (cancellation.state === 'paid' && !acceptPaid)
      throw new ConflictException({
        code: 'COURIER_CANCELLATION_PAID',
        message: 'Отмена стала платной. Проверьте цену и подтвердите.',
      });
    const state = cancellation.state;
    const reference = attempt.providerReference;
    if (reference)
      await this.staffErrors(() =>
        this.provider.cancelDelivery(reference, state),
      );
    await this.prisma.$transaction(async (tx) => {
      const closed = await tx.deliveryAttempt.updateMany({
        where: { id: attempt.id, terminalAt: null },
        data: {
          status: DeliveryAttemptStatus.CANCELLED,
          terminalAt: new Date(),
        },
      });
      // The poll may have seen the cancellation first and released the order.
      if (closed.count === 1)
        await this.deliveries.releaseToReady(tx, fulfillment, {
          idempotencyKey: `courier:released:${attempt.id}`,
          reason: 'Курьер отменён из админки',
          actorUserId,
        });
    });
    return this.state(id);
  }

  /** For a courier called in the Yandex app, or when the API gave no link. */
  async setLink(id: string, url: string, actorUserId: string) {
    const fulfillment = await this.load(id);
    const trackingSnapshot = { url, updatedAt: new Date().toISOString() };
    const attempt = fulfillment.deliveryAttempts.find(
      (item) =>
        !item.terminalAt &&
        (item.providerReference || item.provider === MANUAL_DELIVERY),
    );
    if (attempt) {
      await this.prisma.deliveryAttempt.update({
        where: { id: attempt.id },
        data: { trackingSnapshot },
      });
      return this.state(id);
    }
    if (fulfillment.status !== DailyFulfillmentStatus.READY)
      throw new ConflictException({
        code: 'DAILY_ORDER_NOT_READY',
        message:
          'Ссылку можно добавить, когда заказ в статусе «Готов к передаче».',
      });
    const attemptNumber =
      (fulfillment.deliveryAttempts[0]?.attemptNumber ?? 0) + 1;
    await this.prisma.$transaction(async (tx) => {
      const changed = await tx.dailyFulfillment.updateMany({
        where: { id, version: fulfillment.version },
        data: {
          status: DailyFulfillmentStatus.DELIVERY_CREATED,
          version: { increment: 1 },
        },
      });
      const job = await tx.deliveryJob.updateMany({
        where: {
          fulfillmentId: id,
          status: { not: DeliveryJobStatus.PROCESSING },
        },
        data: { status: DeliveryJobStatus.CANCELLED, lastError: null },
      });
      if (changed.count !== 1 || (fulfillment.deliveryJob && job.count !== 1))
        throw new ConflictException({
          code: 'COURIER_ORDER_IN_PROGRESS',
          message: 'Курьера по этому заказу уже вызывают.',
        });
      // An order request that never got an answer was not accepted either.
      await tx.deliveryAttempt.updateMany({
        where: { fulfillmentId: id, terminalAt: null },
        data: {
          status: DeliveryAttemptStatus.FAILED,
          terminalAt: new Date(),
        },
      });
      await tx.deliveryAttempt.create({
        data: {
          fulfillmentId: id,
          attemptNumber,
          provider: MANUAL_DELIVERY,
          idempotencyKey: `delivery:create:${id}:${attemptNumber}`,
          status: DeliveryAttemptStatus.CREATED,
          requestSnapshot: {},
          trackingSnapshot,
        },
      });
      await tx.dailyFulfillmentEvent.create({
        data: {
          fulfillmentId: id,
          idempotencyKey: `delivery:create:${id}:${attemptNumber}:created`,
          type: 'STATUS_TRANSITION',
          fromStatus: DailyFulfillmentStatus.READY,
          toStatus: DailyFulfillmentStatus.DELIVERY_CREATED,
          actorType: 'STAFF',
          actorUserId,
          reason: 'Добавлена ссылка на курьера',
        },
      });
    });
    return this.state(id);
  }

  private cancellable(fulfillment: LoadedFulfillment) {
    const attempt = fulfillment.deliveryAttempts.find(
      (item) => !item.terminalAt,
    );
    if (!attempt || !beforePickup.includes(fulfillment.status))
      throw new ConflictException({
        code: 'COURIER_CANNOT_BE_CANCELLED',
        message: 'Отменять нечего: курьера нет или он уже забрал заказ.',
      });
    if (attempt.providerReference && attempt.provider !== this.provider.name)
      throw new ConflictException({
        code: 'COURIER_PROVIDER_CHANGED',
        message: 'Этот курьер вызван через другую службу доставки.',
      });
    return attempt;
  }

  private async cancellationOf(attempt: {
    providerReference: string | null;
  }): Promise<DeliveryCancellation> {
    const reference = attempt.providerReference;
    return reference
      ? this.staffErrors(() => this.provider.getCancellation(reference))
      : { state: 'free' };
  }

  private async load(id: string): Promise<LoadedFulfillment> {
    const fulfillment = await this.prisma.dailyFulfillment.findUnique({
      where: { id },
      include: courierInclude,
    });
    if (!fulfillment) throw new NotFoundException('Daily order not found');
    return fulfillment;
  }

  private async staffErrors<T>(call: () => Promise<T>): Promise<T> {
    try {
      return await call();
    } catch (error) {
      if (error instanceof DeliveryProviderError)
        throw new BadGatewayException({
          code: 'DELIVERY_PROVIDER_ERROR',
          message: error.message,
          details: { providerCode: error.code },
        });
      throw error;
    }
  }
}
