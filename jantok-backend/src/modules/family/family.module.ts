import { Global, Module } from '@nestjs/common';
import { FamilyController } from './family.controller.js';
import { FamilyAccessService } from './family-access.service.js';

@Global()
@Module({
  controllers: [FamilyController],
  providers: [FamilyAccessService],
  exports: [FamilyAccessService],
})
export class FamilyModule {}
