import { Module } from '@nestjs/common';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { AccountService } from './account.service.js';
import { JwtAuthGuard } from './jwt-auth.guard.js';
import {
  AutocallOtpProvider,
  LocalOtpProvider,
  MobizonOtpProvider,
  OTP_PROVIDER,
  UnconfiguredOtpProvider,
} from './otp-provider.js';

@Module({
  controllers: [AuthController],
  providers: [
    AuthService,
    AccountService,
    JwtAuthGuard,
    LocalOtpProvider,
    MobizonOtpProvider,
    AutocallOtpProvider,
    UnconfiguredOtpProvider,
    {
      provide: OTP_PROVIDER,
      inject: [
        LocalOtpProvider,
        MobizonOtpProvider,
        AutocallOtpProvider,
        UnconfiguredOtpProvider,
      ],
      useFactory: (
        local: LocalOtpProvider,
        mobizon: MobizonOtpProvider,
        autocall: AutocallOtpProvider,
        unconfigured: UnconfiguredOtpProvider,
      ) => {
        const mode = process.env.OTP_PROVIDER_MODE ?? 'local';
        if (mode === 'local') return local;
        if (mode === 'autocall') return autocall;
        return mode === 'mobizon' ? mobizon : unconfigured;
      },
    },
  ],
  exports: [AuthService, JwtAuthGuard],
})
export class AuthModule {}
