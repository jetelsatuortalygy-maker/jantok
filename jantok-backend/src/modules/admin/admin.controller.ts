import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  CurrentAuth,
  RequestId,
  type AuthContext,
} from '../../common/auth-context.js';
import { PrismaService } from '../../database/prisma.service.js';
import { PermissionsGuard, RequirePermission } from './permissions.guard.js';
import { AdminOperationsService } from './admin-operations.service.js';
import {
  AdminClubTierDto,
  AdminAddonDto,
  AdminAccessRequestDto,
  AdminBlockCustomerDto,
  AdminCreateEmployeeDto,
  AdminEmployeeRoleDto,
  AdminFreeDayDto,
  AdminLoyaltySettingsDto,
  AdminManualSubscriptionDto,
  AdminNotificationTemplateDto,
  AdminPromoCodeDto,
  AdminReviewModerationDto,
  AdminReferralTierDto,
  AdminSkipExceptionDto,
  AdminUpdateEmployeeDto,
} from './admin.dto.js';
import { AdminGovernanceService } from './admin-governance.service.js';
import { AdminResourceService } from './admin-resource.service.js';
@Controller('staff')
@UseGuards(PermissionsGuard)
export class AdminController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly operations: AdminOperationsService,
    private readonly governance: AdminGovernanceService,
    private readonly resources: AdminResourceService,
  ) {}
  @Get('me')
  @RequirePermission('staff.access')
  get(@CurrentAuth() auth: AuthContext) {
    return this.prisma.employee.findUniqueOrThrow({
      where: { userId: auth.userId },
      include: {
        user: { select: { firstName: true, lastName: true } },
        roles: {
          include: {
            role: {
              include: { permissions: { include: { permission: true } } },
            },
          },
        },
      },
    });
  }

  @Get('resources/:resource')
  @RequirePermission('staff.access')
  resource(
    @CurrentAuth() auth: AuthContext,
    @Param('resource') resource: string,
    @Query('page') page?: string,
    @Query('pageSize') pageSize?: string,
    @Query('date') date?: string,
    @Query('q') query?: string,
  ) {
    return this.resources.list(
      resource,
      auth.permissions ?? [],
      Number(page ?? 1),
      Number(pageSize ?? 25),
      date,
      typeof query === 'string' ? query : '',
    );
  }

  @Get('inventory/:ingredientId/movements')
  @RequirePermission('inventory.manage')
  inventoryMovements(@Param('ingredientId') ingredientId: string) {
    return this.prisma.inventoryMovement.findMany({
      where: { ingredientId },
      select: {
        id: true,
        type: true,
        quantity: true,
        canonicalUnit: true,
        reason: true,
        occurredAt: true,
        sourceLocation: { select: { name: true } },
        targetLocation: { select: { name: true } },
      },
      orderBy: { occurredAt: 'desc' },
      take: 6,
    });
  }

  @Post('access-requests')
  @RequirePermission('staff.access')
  async requestAccess(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Body() dto: AdminAccessRequestDto,
  ) {
    const permission = await this.prisma.permission.findUnique({
      where: { code: dto.permission },
    });
    if (!permission) throw new BadRequestException('Unknown permission');
    await this.prisma.auditLog.create({
      data: {
        actorUserId: auth.userId,
        actorEmployeeId: auth.employeeId,
        action: 'ACCESS_REQUESTED',
        entityType: 'Permission',
        reason: dto.reason,
        newValues: { permission: dto.permission },
        requestId,
      },
    });
    return { recorded: true, granted: false };
  }

  @Get('dashboard')
  @RequirePermission('analytics.view')
  dashboard() {
    return this.governance.dashboard();
  }

  @Get('customers')
  @RequirePermission('users.view')
  customers(
    @Query('q') query?: string,
    @Query('page') page?: string,
    @Query('pageSize') pageSize?: string,
    @Query('status') status?: string,
  ) {
    return this.governance.customers(
      query,
      Number(page ?? 1),
      Number(pageSize ?? 25),
      status,
    );
  }

  @Patch('customers/:id/block')
  @RequirePermission('users.edit')
  blockCustomer(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminBlockCustomerDto,
  ) {
    return this.governance.blockCustomer(
      auth.userId,
      auth.employeeId!,
      id,
      dto,
      requestId,
    );
  }

  @Get('roles')
  @RequirePermission('roles.manage')
  roles() {
    return this.governance.roles();
  }

  @Get('employees')
  @RequirePermission('employees.manage')
  employees() {
    return this.governance.employees();
  }

  @Post('employees')
  @RequirePermission('roles.manage')
  createEmployee(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Body() dto: AdminCreateEmployeeDto,
  ) {
    return this.governance.createEmployee(
      { userId: auth.userId, employeeId: auth.employeeId!, requestId },
      dto,
    );
  }

  // Setting a password or a role can hand out any right, so both need the
  // permission for roles, not only for the employee list.
  @Patch('employees/:id')
  @RequirePermission('roles.manage')
  updateEmployee(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AdminUpdateEmployeeDto,
  ) {
    return this.governance.updateEmployee(
      { userId: auth.userId, employeeId: auth.employeeId!, requestId },
      id,
      dto,
    );
  }

  @Post('employees/:id/roles')
  @RequirePermission('roles.manage')
  assignRole(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminEmployeeRoleDto,
  ) {
    return this.governance.assignRole(
      auth.userId,
      auth.employeeId!,
      id,
      dto.roleCode,
      dto.reason,
      requestId,
    );
  }

  @Delete('employees/:id/roles')
  @RequirePermission('roles.manage')
  removeRole(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminEmployeeRoleDto,
  ) {
    return this.governance.removeRole(
      auth.userId,
      auth.employeeId!,
      id,
      dto.roleCode,
      dto.reason,
      requestId,
    );
  }

  @Get('audit-logs')
  @RequirePermission('audit.view')
  auditLogs(
    @Query('page') page?: string,
    @Query('pageSize') pageSize?: string,
    @Query('entityType') entityType?: string,
  ) {
    return this.governance.auditLogs(
      Number(page ?? 1),
      Number(pageSize ?? 50),
      entityType,
    );
  }

  @Get('reviews')
  @RequirePermission('reviews.manage')
  reviews(@Query('status') status?: never) {
    return this.governance.reviews(status);
  }

  @Patch('reviews/:id')
  @RequirePermission('reviews.manage')
  moderateReview(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminReviewModerationDto,
  ) {
    return this.governance.moderateReview(
      auth.userId,
      auth.employeeId!,
      id,
      dto,
      requestId,
    );
  }

  @Get('notification-templates')
  @RequirePermission('notifications.manage')
  templates() {
    return this.governance.templates();
  }

  @Post('notification-templates')
  @RequirePermission('notifications.manage')
  createTemplate(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Body() dto: AdminNotificationTemplateDto,
  ) {
    return this.governance.createTemplate(
      auth.userId,
      auth.employeeId!,
      dto,
      requestId,
    );
  }

  @Post('households/:id/subscriptions/manual')
  @RequirePermission('subscriptions.create')
  manualSubscription(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminManualSubscriptionDto,
  ) {
    return this.operations.manualSubscription(auth.userId, id, dto, requestId);
  }

  @Get('stage2-config')
  @RequirePermission('pricing.manage')
  async stage2Config() {
    const [pricing, cutoffs] = await Promise.all([
      this.prisma.pricingRuleSet.findMany({ orderBy: { version: 'desc' } }),
      this.prisma.cutoffPolicy.findMany({ orderBy: { version: 'desc' } }),
    ]);
    return { pricing, cutoffs };
  }

  @Get('stage4-config')
  @RequirePermission('loyalty.manage')
  async stage4Config() {
    const [settings, promos, referralTiers, clubTiers, addonCategories] =
      await Promise.all([
        this.prisma.loyaltySettings.findMany({ orderBy: { version: 'desc' } }),
        this.prisma.promoCode.findMany({ orderBy: { createdAt: 'desc' } }),
        this.prisma.referralTier.findMany({
          orderBy: { minQualifiedReferrals: 'asc' },
        }),
        this.prisma.clubTier.findMany({
          orderBy: { thresholdPaidCycles: 'asc' },
        }),
        this.prisma.addonCategory.findMany({ orderBy: { sortOrder: 'asc' } }),
      ]);
    return { settings, promos, referralTiers, clubTiers, addonCategories };
  }

  @Get('addon-categories')
  @RequirePermission('menu.edit')
  addonCategories() {
    return this.prisma.addonCategory.findMany({
      where: { active: true },
      select: { id: true, nameRu: true },
      orderBy: { sortOrder: 'asc' },
    });
  }

  @Post('addons')
  @RequirePermission('menu.edit')
  createAddon(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Body() dto: AdminAddonDto,
  ) {
    return this.saveAddon(auth, requestId, dto);
  }

  @Patch('addons/:id')
  @RequirePermission('menu.edit')
  updateAddon(
    @CurrentAuth() auth: AuthContext,
    @RequestId() requestId: string,
    @Param('id') id: string,
    @Body() dto: AdminAddonDto,
  ) {
    return this.saveAddon(auth, requestId, dto, id);
  }

  private saveAddon(
    auth: AuthContext,
    requestId: string,
    dto: AdminAddonDto,
    id?: string,
  ) {
    const { reason, ...fields } = dto;
    const values = {
      ...fields,
      nameKk: fields.nameKk?.trim() || fields.nameRu.trim(),
      nameEn: fields.nameEn?.trim() || fields.nameRu.trim(),
      categoryId: fields.categoryId ?? null,
      compositionRu: fields.compositionRu?.trim() || null,
      photoUrl: fields.photoUrl?.trim() || null,
    };
    return this.prisma.$transaction(async (tx) => {
      const previous = id
        ? await tx.addon.findUniqueOrThrow({ where: { id } })
        : null;
      if (dto.active && !previous?.verified) {
        throw new BadRequestException(
          'Addon must be verified before publication',
        );
      }
      const addon = id
        ? await tx.addon.update({ where: { id }, data: values })
        : await tx.addon.create({ data: values });
      await tx.auditLog.create({
        data: {
          actorUserId: auth.userId,
          actorEmployeeId: auth.employeeId,
          action: id ? 'ADDON_UPDATED' : 'ADDON_CREATED',
          entityType: 'Addon',
          entityId: addon.id,
          reason,
          oldValues: previous
            ? {
                code: previous.code,
                nameRu: previous.nameRu,
                priceKzt: previous.priceKzt,
                categoryId: previous.categoryId,
                compositionRu: previous.compositionRu,
                photoUrl: previous.photoUrl,
                active: previous.active,
              }
            : undefined,
          newValues: values,
          requestId,
        },
      });
      return addon;
    });
  }

  @Get('stage5-config')
  @RequirePermission('delivery.manage')
  async stage5Config() {
    const [settings, zones, slots] = await Promise.all([
      this.prisma.deliverySettings.findMany({ orderBy: { version: 'desc' } }),
      this.prisma.deliveryZone.findMany({ orderBy: { version: 'desc' } }),
      this.prisma.deliverySlot.findMany({ orderBy: { sortOrder: 'asc' } }),
    ]);
    return {
      settings,
      zones,
      slots,
      warning:
        'DEMO geometry and simulator capabilities are forbidden in production. Slot deletion is not exposed; migrate referenced orders first.',
    };
  }

  @Post('stage4-config/settings')
  @RequirePermission('loyalty.manage')
  loyaltySettings(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: AdminLoyaltySettingsDto,
  ) {
    return this.operations.createLoyaltySettings(auth.userId, dto);
  }

  @Post('stage4-config/promos')
  @RequirePermission('loyalty.manage')
  promo(@CurrentAuth() auth: AuthContext, @Body() dto: AdminPromoCodeDto) {
    return this.operations.upsertPromo(auth.userId, dto);
  }

  @Post('stage4-config/referral-tiers')
  @RequirePermission('loyalty.manage')
  referralTier(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: AdminReferralTierDto,
  ) {
    return this.operations.upsertReferralTier(auth.userId, dto);
  }

  @Post('stage4-config/club-tiers')
  @RequirePermission('loyalty.manage')
  clubTier(@CurrentAuth() auth: AuthContext, @Body() dto: AdminClubTierDto) {
    return this.operations.upsertClubTier(auth.userId, dto);
  }

  @Post('subscriptions/:id/skip-exception')
  @RequirePermission('cutoff.override')
  skipException(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: AdminSkipExceptionDto,
  ) {
    return this.operations.skipException(auth.userId, id, dto);
  }

  @Post('subscriptions/:id/free-day')
  @RequirePermission('cutoff.override')
  freeDay(
    @CurrentAuth() auth: AuthContext,
    @Param('id') id: string,
    @Body() dto: AdminFreeDayDto,
  ) {
    return this.operations.freeDay(auth.userId, id, dto);
  }
}
