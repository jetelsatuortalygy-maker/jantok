import {
  BadRequestException,
  Inject,
  Injectable,
  Logger,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { Redis } from 'ioredis';
import { REDIS } from '../../redis/redis.module.js';
import { AutocallError, sendAutocallCode } from './autocall-sms.client.js';
import { MobizonError, MobizonSmsClient } from './mobizon-sms.client.js';

export const OTP_PROVIDER = Symbol('OTP_PROVIDER');

export interface OtpProvider {
  send(
    phone: string,
    challengeId: string,
    code: string,
    ttlSeconds: number,
  ): Promise<void>;
  readDevelopmentInbox(
    phone: string,
  ): Promise<{ challengeId: string; code: string } | null>;
}

@Injectable()
export class LocalOtpProvider implements OtpProvider {
  constructor(@Inject(REDIS) private readonly redis: Redis) {}
  async send(
    phone: string,
    challengeId: string,
    code: string,
    ttlSeconds: number,
  ) {
    await this.redis.set(
      `otp:inbox:${phone}`,
      JSON.stringify({ challengeId, code }),
      'EX',
      ttlSeconds,
    );
  }
  async readDevelopmentInbox(phone: string) {
    const value = await this.redis.get(`otp:inbox:${phone}`);
    return value
      ? (JSON.parse(value) as { challengeId: string; code: string })
      : null;
  }
}

@Injectable()
export class UnconfiguredOtpProvider implements OtpProvider {
  async send() {
    throw new ServiceUnavailableException({
      code: 'OTP_PROVIDER_NOT_CONFIGURED',
      message: 'The SMS provider has not been configured for this environment',
    });
  }

  async readDevelopmentInbox() {
    return null;
  }
}

@Injectable()
export class AutocallOtpProvider implements OtpProvider {
  private readonly logger = new Logger(AutocallOtpProvider.name);

  async send(phone: string, challengeId: string, code: string) {
    try {
      await sendAutocallCode(phone, code, challengeId);
    } catch (error) {
      // Neither the phone nor the code may reach the logs.
      this.logger.error(
        `SMS for challenge ${challengeId} was not sent: AutoCall ${
          error instanceof AutocallError ? error.message : 'unexpected error'
        }`,
      );
      if (
        error instanceof AutocallError &&
        ['country_not_allowed', 'number_blocked'].includes(error.reason)
      )
        throw new BadRequestException({
          code: 'INVALID_PHONE',
          message: 'The SMS provider rejected this phone number',
        });
      throw new ServiceUnavailableException({
        code: 'SMS_SEND_FAILED',
        message: 'The SMS code could not be sent',
      });
    }
  }

  async readDevelopmentInbox() {
    return null;
  }
}

/** Fits one 70-character Cyrillic segment; "код" reads the same in Kazakh. */
export function otpSmsText(code: string) {
  return `JanTok: код ${code}. Никому его не сообщайте.`;
}

@Injectable()
export class MobizonOtpProvider implements OtpProvider {
  private readonly logger = new Logger(MobizonOtpProvider.name);

  async send(phone: string, challengeId: string, code: string) {
    try {
      const result = await MobizonSmsClient.fromEnvironment().send(
        phone,
        otpSmsText(code),
      );
      if (result.senderRejected)
        this.logger.warn(
          `SMS for challenge ${challengeId} used the shared sender: Mobizon refused MOBIZON_SENDER`,
        );
      if (result.awaitingModeration)
        this.logger.warn(
          `SMS for challenge ${challengeId} waits for Mobizon moderation (campaign ${result.campaignId})`,
        );
    } catch (error) {
      // Neither the phone nor the code may reach the logs.
      this.logger.error(
        `SMS for challenge ${challengeId} was not sent: ${
          error instanceof MobizonError
            ? `code ${error.code ?? '-'}, ${error.message} ${error.fields.join(',')}`
            : 'unexpected error'
        }`,
      );
      if (error instanceof MobizonError && error.fields.includes('recipient'))
        throw new BadRequestException({
          code: 'INVALID_PHONE',
          message: 'The SMS provider rejected this phone number',
        });
      throw new ServiceUnavailableException({
        code: 'SMS_SEND_FAILED',
        message: 'The SMS code could not be sent',
      });
    }
  }

  async readDevelopmentInbox() {
    return null;
  }
}
