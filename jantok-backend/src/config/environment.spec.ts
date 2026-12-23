import { validateEnvironment } from './environment.js';

const base = {
  DATABASE_URL: 'postgresql://localhost/test',
  REDIS_URL: 'redis://localhost',
  S3_ENDPOINT: 'http://localhost:9000',
  S3_BUCKET: 'test',
  S3_ACCESS_KEY_ID: 'test',
  S3_SECRET_ACCESS_KEY: 'test',
  JWT_ACCESS_SECRET: 'a'.repeat(32),
  JWT_REFRESH_SECRET: 'b'.repeat(32),
  SESSION_SECRET: 'c'.repeat(32),
  OTP_HASH_SECRET: 'd'.repeat(32),
  PII_ENCRYPTION_KEY: '01'.repeat(32),
  JWT_ACCESS_TTL_SECONDS: '900',
  JWT_REFRESH_TTL_SECONDS: '2592000',
  OTP_CODE_LENGTH: '6',
  OTP_TTL_SECONDS: '300',
  OTP_RESEND_SECONDS: '60',
  OTP_MAX_ATTEMPTS: '5',
  OTP_RATE_LIMIT_WINDOW_SECONDS: '3600',
  OTP_RATE_LIMIT_PER_PHONE: '5',
  OTP_RATE_LIMIT_PER_IP: '20',
  OTP_RATE_LIMIT_PER_DEVICE: '10',
  STAFF_LOGIN_RATE_LIMIT_PER_PHONE: '60',
  STAFF_LOGIN_RATE_LIMIT_PER_IP: '20',
  PAYMENT_PROVIDER_MODE: 'unconfigured',
  FISCALIZATION_PROVIDER_MODE: 'unconfigured',
  DELIVERY_PROVIDER_MODE: 'unconfigured',
  PUSH_PROVIDER_MODE: 'unconfigured',
};

const productionBase = {
  ...base,
  APP_ENV: 'production',
  OTP_PROVIDER_MODE: 'unconfigured',
  DATABASE_URL:
    'postgresql://user:secret@db.example.kz:5432/jantok?sslmode=require',
  REDIS_URL: 'rediss://:secret@redis.example.kz:6379/0',
  S3_ENDPOINT: 'https://s3.example.kz',
  CORS_ORIGINS: 'https://app.example.kz',
  SUPER_ADMIN_PHONE_1: '+77000000001',
  SUPER_ADMIN_PHONE_2: '+77000000002',
};

describe('environment safety', () => {
  it('rejects preview credentials outside local/test', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'staging',
        OTP_PROVIDER_MODE: 'local',
        DEMO_STAFF_PASSWORD: 'JantokDemo2026!',
      }),
    ).toThrow('Demo credentials are allowed only');
    expect(() =>
      validateEnvironment({
        ...productionBase,
        DEMO_STAFF_PASSWORD: 'JantokDemo2026!',
      }),
    ).toThrow('Demo credentials are allowed only');
  });
  it('rejects local OTP in production', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'local',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('forbidden');
  });
  it.each([
    'PAYMENT_PROVIDER_MODE',
    'FISCALIZATION_PROVIDER_MODE',
    'DELIVERY_PROVIDER_MODE',
    'PUSH_PROVIDER_MODE',
  ])('rejects local %s in production', (name) => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        [name]: 'local',
        PAYMENT_SIMULATOR_WEBHOOK_SECRET: 'p'.repeat(32),
        DELIVERY_SIMULATOR_WEBHOOK_SECRET: 'd'.repeat(32),
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('forbidden');
  });
  it('requires distinct production super administrators', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000001',
      }),
    ).toThrow('distinct');
  });
  it('rejects demo seed in production', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        DEMO_SEED_ENABLED: 'true',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('DEMO_SEED_ENABLED=true is forbidden');
  });
  it('rejects an adapter mode that has no implementation', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'staging',
        OTP_PROVIDER_MODE: 'invented-vendor',
      }),
    ).toThrow('OTP_PROVIDER_MODE must be');
  });
  const yandex = {
    DELIVERY_PROVIDER_MODE: 'yandex',
    YANDEX_DELIVERY_API_TOKEN: 'token',
    YANDEX_DELIVERY_SOURCE_NAME: 'Кухня',
    YANDEX_DELIVERY_SOURCE_PHONE: '+77010000000',
    YANDEX_DELIVERY_SOURCE_EMAIL: 'kitchen@example.kz',
    DELIVERY_PICKUP_ADDRESS: 'Астана, улица Кенесары, 1',
    DELIVERY_PICKUP_LATITUDE: '51.16',
    DELIVERY_PICKUP_LONGITUDE: '71.42',
  };
  it('accepts real SMS and courier providers in production', () => {
    expect(() =>
      validateEnvironment({
        ...productionBase,
        ...yandex,
        OTP_PROVIDER_MODE: 'mobizon',
        MOBIZON_API_KEY: 'key',
      }),
    ).not.toThrow();
  });
  it('names the variable a real provider is missing', () => {
    expect(() =>
      validateEnvironment({
        ...productionBase,
        OTP_PROVIDER_MODE: 'mobizon',
        MOBIZON_API_KEY: '',
      }),
    ).toThrow('requires MOBIZON_API_KEY');
    for (const [name, value, message] of [
      ['YANDEX_DELIVERY_API_TOKEN', 'REPLACE_ME', 'YANDEX_DELIVERY_API_TOKEN'],
      [
        'DELIVERY_PICKUP_ADDRESS',
        'JANTOK DEMO KITCHEN',
        'real DELIVERY_PICKUP',
      ],
      ['DELIVERY_PICKUP_LATITUDE', 'north', 'WGS84'],
      ['YANDEX_DELIVERY_SOURCE_PHONE', '8701', 'E.164'],
      ['YANDEX_DELIVERY_API_URL', 'http://proxy', 'HTTPS'],
      ['YANDEX_DELIVERY_TAXI_CLASS', 'truck', 'TAXI_CLASS'],
    ])
      expect(() =>
        validateEnvironment({ ...productionBase, ...yandex, [name]: value }),
      ).toThrow(message);
  });
  it('rejects a production template until external endpoints are set', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        S3_BUCKET: 'REPLACE_PRODUCTION_BUCKET',
        CORS_ORIGINS: 'https://app.example.kz',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('S3_BUCKET still contains a placeholder');
  });
  it('rejects wildcard and non-HTTPS production origins', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        CORS_ORIGINS: '*',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('exact HTTPS origins');
  });
  it('requires HTTPS for production object storage', () => {
    expect(() =>
      validateEnvironment({
        ...base,
        APP_ENV: 'production',
        OTP_PROVIDER_MODE: 'unconfigured',
        CORS_ORIGINS: 'https://app.example.kz',
        SUPER_ADMIN_PHONE_1: '+77000000001',
        SUPER_ADMIN_PHONE_2: '+77000000002',
      }),
    ).toThrow('S3_ENDPOINT must use HTTPS');
  });
  it('requires TLS for production PostgreSQL and Redis', () => {
    expect(() => validateEnvironment(productionBase)).not.toThrow();
    expect(() =>
      validateEnvironment({
        ...productionBase,
        DATABASE_URL: 'postgresql://user:secret@db.example.kz:5432/jantok',
      }),
    ).toThrow('sslmode=require or verify-full');
    expect(() =>
      validateEnvironment({
        ...productionBase,
        REDIS_URL: 'redis://:secret@redis.example.kz:6379/0',
      }),
    ).toThrow('rediss://');
    expect(() =>
      validateEnvironment({
        ...productionBase,
        REDIS_URL: 'rediss://redis.example.kz:6379/0',
      }),
    ).toThrow('authentication');
  });
});
