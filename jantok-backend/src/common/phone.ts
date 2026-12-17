import { BadRequestException } from '@nestjs/common';
import { parsePhoneNumberFromString } from 'libphonenumber-js';

/** E.164 phone limited to PHONE_ALLOWED_COUNTRIES (default KZ). */
export function normalizeCustomerPhone(raw: string) {
  const parsed = parsePhoneNumberFromString(raw, 'KZ');
  if (!parsed?.isValid())
    throw new BadRequestException({
      code: 'INVALID_PHONE',
      message: 'Phone must be a valid number',
    });
  const allowedCountries = (process.env.PHONE_ALLOWED_COUNTRIES ?? 'KZ')
    .split(',')
    .map((value) => value.trim().toUpperCase())
    .filter(Boolean);
  if (!parsed.country || !allowedCountries.includes(parsed.country))
    throw new BadRequestException({
      code: 'PHONE_COUNTRY_NOT_SUPPORTED',
      message: 'Only Kazakhstan phone numbers are supported',
    });
  return parsed.number;
}
