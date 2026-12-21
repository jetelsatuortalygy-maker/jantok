import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  UseGuards,
} from '@nestjs/common';
import { CurrentAuth, type AuthContext } from '../../common/auth-context.js';
import {
  PermissionsGuard,
  RequirePermission,
} from '../admin/permissions.guard.js';
import { CancelCourierDto, CourierLinkDto } from './courier.dto.js';
import { CourierService } from './courier.service.js';

@Controller('staff/daily-orders/:id/courier')
@UseGuards(PermissionsGuard)
export class CourierController {
  constructor(private readonly couriers: CourierService) {}

  @Get()
  @RequirePermission('delivery.manage')
  state(@Param('id', ParseUUIDPipe) id: string) {
    return this.couriers.state(id);
  }

  @Post('quote')
  @RequirePermission('delivery.manage')
  quote(@Param('id', ParseUUIDPipe) id: string) {
    return this.couriers.quote(id);
  }

  @Post('order')
  @RequirePermission('delivery.manage')
  order(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.couriers.order(id, auth.userId);
  }

  @Get('cancellation')
  @RequirePermission('delivery.manage')
  cancellation(@Param('id', ParseUUIDPipe) id: string) {
    return this.couriers.cancellation(id);
  }

  @Post('cancel')
  @RequirePermission('delivery.manage')
  cancel(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CancelCourierDto,
  ) {
    return this.couriers.cancel(id, auth.userId, dto.acceptPaid === true);
  }

  @Put('link')
  @RequirePermission('delivery.manage')
  link(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CourierLinkDto,
  ) {
    return this.couriers.setLink(id, dto.url, auth.userId);
  }
}
