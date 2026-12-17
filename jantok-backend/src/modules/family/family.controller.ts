import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
} from '@nestjs/common';
import { IsString, MaxLength, MinLength } from 'class-validator';
import {
  CurrentAuth,
  RequestId,
  type AuthContext,
} from '../../common/auth-context.js';
import { FamilyAccessService } from './family-access.service.js';

export class InviteCoAdultDto {
  @IsString() @MinLength(5) @MaxLength(32) phone!: string;
}

@Controller('household')
export class FamilyController {
  constructor(private readonly family: FamilyAccessService) {}

  @Get('co-adults')
  list(@CurrentAuth() auth: AuthContext) {
    return this.family.list(auth.userId);
  }

  @Post('co-adults')
  invite(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: InviteCoAdultDto,
    @RequestId() requestId: string,
  ) {
    return this.family.invite(auth.userId, dto.phone, requestId);
  }

  @Delete('co-adults/:id')
  revoke(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @RequestId() requestId: string,
  ) {
    return this.family.revoke(auth.userId, id, requestId);
  }

  @Get('invitations')
  invitations(@CurrentAuth() auth: AuthContext) {
    return this.family.invitations(auth.userId);
  }

  @Post('invitations/:id/accept')
  accept(
    @CurrentAuth() auth: AuthContext,
    @Param('id', ParseUUIDPipe) id: string,
    @RequestId() requestId: string,
  ) {
    return this.family.accept(auth.userId, id, requestId);
  }

  @Post('shared/leave')
  leave(@CurrentAuth() auth: AuthContext, @RequestId() requestId: string) {
    return this.family.leave(auth.userId, requestId);
  }
}
