import { Module } from '@nestjs/common';
import { NutritionController } from './nutrition.controller.js';
import { NutritionService } from './nutrition.service.js';
import { OrderSafetyService } from './order-safety.service.js';
@Module({
  controllers: [NutritionController],
  providers: [NutritionService, OrderSafetyService],
  exports: [NutritionService, OrderSafetyService],
})
export class NutritionModule {}
