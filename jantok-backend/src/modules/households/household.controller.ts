import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
  Query,
} from '@nestjs/common';
import {
  CurrentAuth,
  Public,
  type AuthContext,
} from '../../common/auth-context.js';
import {
  AddressDto,
  CreateMemberDto,
  QuestionnaireDto,
  SelectServiceDayAddressDto,
  UpdateAddressDto,
  UpdateMemberDto,
  SaveOnboardingDraftDto,
} from './household.dto.js';
import { HouseholdService } from './household.service.js';
import { HouseholdDraftService } from './household-draft.service.js';
import { FamilyAccessService } from '../family/family-access.service.js';

@Controller()
export class HouseholdController {
  constructor(
    private readonly service: HouseholdService,
    private readonly drafts: HouseholdDraftService,
    private readonly family: FamilyAccessService,
  ) {}
  @Get('household/onboarding-draft') draft(@CurrentAuth() auth: AuthContext) {
    return this.drafts.get(auth.userId);
  }
  @Put('household/onboarding-draft') saveDraft(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SaveOnboardingDraftDto,
  ) {
    return this.drafts.save(auth.userId, dto);
  }
  @Delete('household/onboarding-draft') deleteDraft(
    @CurrentAuth() auth: AuthContext,
    @Query('version', ParseIntPipe) version: number,
  ) {
    return this.drafts.remove(auth.userId, version);
  }
  @Patch('household/members/:id') updateMember(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: UpdateMemberDto,
  ) {
    return this.service.updateMember(auth.userId, id, dto);
  }
  @Delete('household/members/:id') deleteMember(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Query('version', ParseIntPipe) version: number,
  ) {
    return this.service.deleteMember(auth.userId, id, version);
  }
  @Get('household') async get(@CurrentAuth() auth: AuthContext) {
    const ownerId = await this.family.familyOwnerId(auth.userId);
    const household = await this.service.get(ownerId);
    return {
      ...household,
      access: ownerId === auth.userId ? 'OWNER' : 'CO_ADULT',
    };
  }
  @Post('household/members') member(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: CreateMemberDto,
  ) {
    return this.service.createMember(auth.userId, dto);
  }
  @Put('household/members/:id/questionnaire') questionnaire(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: QuestionnaireDto,
  ) {
    return this.service.saveQuestionnaire(auth.userId, id, dto);
  }
  @Post('household/addresses') address(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: AddressDto,
  ) {
    return this.service.saveAddress(auth.userId, dto);
  }
  @Patch('household/addresses/:id') updateAddress(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: UpdateAddressDto,
  ) {
    return this.service.updateAddress(auth.userId, id, dto);
  }
  @Delete('household/addresses/:id') deleteAddress(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Query('version', ParseIntPipe) version: number,
  ) {
    return this.service.deleteAddress(auth.userId, id, version);
  }
  @Put('household/service-day-address') serviceDayAddress(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SelectServiceDayAddressDto,
  ) {
    return this.service.selectServiceDayAddress(auth.userId, dto);
  }
  @Public() @Get('catalogs/questionnaire') catalogs() {
    return this.service.catalogs();
  }
}
