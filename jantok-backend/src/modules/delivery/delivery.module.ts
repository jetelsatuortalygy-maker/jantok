import { Global, Module } from '@nestjs/common';
import { DatabaseModule } from '../../database/database.module.js';
import { PermissionsGuard } from '../admin/permissions.guard.js';
import { NutritionModule } from '../nutrition/nutrition.module.js';
import {
  DeliveryController,
  StaffDeliveryController,
} from './delivery.controller.js';
import { DELIVERY_PROVIDER } from './delivery-provider.js';
import {
  LocalDeliveryProvider,
  UnconfiguredDeliveryProvider,
} from './local-delivery-provider.js';
import { YandexDeliveryProvider } from './yandex-delivery-provider.js';
import { CourierController } from './courier.controller.js';
import { CourierService } from './courier.service.js';
import { DeliveryService } from './delivery.service.js';
import { DeliveryZoneService } from './delivery-zone.service.js';

@Global()
@Module({
  imports: [DatabaseModule, NutritionModule],
  controllers: [DeliveryController, StaffDeliveryController, CourierController],
  providers: [
    LocalDeliveryProvider,
    YandexDeliveryProvider,
    UnconfiguredDeliveryProvider,
    PermissionsGuard,
    DeliveryZoneService,
    DeliveryService,
    CourierService,
    {
      provide: DELIVERY_PROVIDER,
      inject: [
        LocalDeliveryProvider,
        YandexDeliveryProvider,
        UnconfiguredDeliveryProvider,
      ],
      useFactory: (
        local: LocalDeliveryProvider,
        yandex: YandexDeliveryProvider,
        unavailable: UnconfiguredDeliveryProvider,
      ) => {
        const mode = process.env.DELIVERY_PROVIDER_MODE ?? 'local';
        if (mode === 'local') return local;
        return mode === 'yandex' ? yandex : unavailable;
      },
    },
  ],
  exports: [DeliveryService, DeliveryZoneService, DELIVERY_PROVIDER],
})
export class DeliveryModule {}
