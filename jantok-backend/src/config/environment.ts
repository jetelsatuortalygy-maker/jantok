type Environment = 'local' | 'test' | 'staging' | 'production';

const allowedEnvironments = new Set<Environment>([
  'local',
  'test',
  'staging',
  'production',
]);

function requireConfigured(
  config: Record<string, unknown>,
  mode: string,
  names: string[],
) {
  for (const name of names) {
    const value = String(config[name] ?? '').trim();
    if (!value || /REPLACE|PLACEHOLDER/i.test(value))
      throw new Error(`${mode} requires ${name}`);
  }
}

/** Provider requests carry the API key, so plain HTTP is only for test stubs. */
function requireHttpsOutsideTests(
  config: Record<string, unknown>,
  appEnv: Environment,
  name: string,
) {
  const value = String(config[name] ?? '').trim();
  if (value && appEnv !== 'test' && !value.startsWith('https://'))
    throw new Error(`${name} must use HTTPS`);
}

function validateRobokassa(
  config: Record<string, unknown>,
  appEnv: Environment,
) {
  requireConfigured(config, 'PAYMENT_PROVIDER_MODE=robokassa', [
    'ROBOKASSA_MERCHANT_LOGIN',
    'ROBOKASSA_PASSWORD_1',
    'ROBOKASSA_PASSWORD_2',
  ]);
  requireHttpsOutsideTests(config, appEnv, 'ROBOKASSA_API_URL');
  // Equal passwords would let anyone who sees a return link forge a payment.
  if (config.ROBOKASSA_PASSWORD_1 === config.ROBOKASSA_PASSWORD_2)
    throw new Error('ROBOKASSA_PASSWORD_1 and _2 must differ');
  if (!['', 'true', 'false'].includes(String(config.ROBOKASSA_TEST_MODE ?? '')))
    throw new Error('ROBOKASSA_TEST_MODE must be true or false');
  if (appEnv === 'production' && config.ROBOKASSA_TEST_MODE === 'true')
    throw new Error('ROBOKASSA_TEST_MODE=true is forbidden in production');
  if (
    !['', 'md5', 'sha256'].includes(
      String(config.ROBOKASSA_HASH_ALGORITHM ?? ''),
    )
  )
    throw new Error('ROBOKASSA_HASH_ALGORITHM must be md5 or sha256');
}

function validateYandexDelivery(
  config: Record<string, unknown>,
  appEnv: Environment,
) {
  requireConfigured(config, 'DELIVERY_PROVIDER_MODE=yandex', [
    'YANDEX_DELIVERY_API_TOKEN',
    'YANDEX_DELIVERY_SOURCE_NAME',
    'YANDEX_DELIVERY_SOURCE_PHONE',
    'YANDEX_DELIVERY_SOURCE_EMAIL',
    'DELIVERY_PICKUP_ADDRESS',
    'DELIVERY_PICKUP_LATITUDE',
    'DELIVERY_PICKUP_LONGITUDE',
  ]);
  requireHttpsOutsideTests(config, appEnv, 'YANDEX_DELIVERY_API_URL');
  if (config.DELIVERY_PICKUP_ADDRESS === 'JANTOK DEMO KITCHEN')
    throw new Error(
      'DELIVERY_PROVIDER_MODE=yandex requires the real DELIVERY_PICKUP_ADDRESS',
    );
  if (!/^\+[1-9]\d{7,14}$/.test(String(config.YANDEX_DELIVERY_SOURCE_PHONE)))
    throw new Error('YANDEX_DELIVERY_SOURCE_PHONE must be an E.164 phone');
  for (const [name, limit] of [
    ['DELIVERY_PICKUP_LATITUDE', 90],
    ['DELIVERY_PICKUP_LONGITUDE', 180],
  ] as const) {
    const value = Number(config[name]);
    if (!Number.isFinite(value) || Math.abs(value) > limit)
      throw new Error(`${name} must be a WGS84 coordinate`);
  }
  if (
    !['courier', 'express', 'cargo'].includes(
      String(config.YANDEX_DELIVERY_TAXI_CLASS || 'express'),
    )
  )
    throw new Error(
      'YANDEX_DELIVERY_TAXI_CLASS must be courier, express or cargo',
    );
}

export function validateEnvironment(config: Record<string, unknown>) {
  const appEnv = String(config.APP_ENV ?? 'local') as Environment;
  if (!allowedEnvironments.has(appEnv)) {
    throw new Error('APP_ENV must be local, test, staging, or production');
  }

  for (const name of ['DATABASE_URL', 'REDIS_URL', 'S3_ENDPOINT']) {
    const value = config[name];
    if (typeof value !== 'string' || value.length === 0) {
      throw new Error(`${name} is required`);
    }
    try {
      new URL(value);
    } catch {
      throw new Error(`${name} must be a valid URL`);
    }
  }

  for (const name of [
    'S3_BUCKET',
    'S3_ACCESS_KEY_ID',
    'S3_SECRET_ACCESS_KEY',
  ]) {
    if (typeof config[name] !== 'string' || config[name].length === 0) {
      throw new Error(`${name} is required`);
    }
  }

  const requiredSecrets = [
    'JWT_ACCESS_SECRET',
    'JWT_REFRESH_SECRET',
    'SESSION_SECRET',
    'OTP_HASH_SECRET',
    'PII_ENCRYPTION_KEY',
  ];
  for (const name of requiredSecrets) {
    if (typeof config[name] !== 'string' || config[name].length < 32) {
      throw new Error(`${name} must contain at least 32 characters`);
    }
  }
  if (!/^[0-9a-fA-F]{64}$/.test(String(config.PII_ENCRYPTION_KEY))) {
    throw new Error(
      'PII_ENCRYPTION_KEY must be exactly 32 bytes encoded as 64 hex characters',
    );
  }
  const numericPolicies: Array<[string, number, number]> = [
    ['JWT_ACCESS_TTL_SECONDS', 60, 86400],
    ['JWT_REFRESH_TTL_SECONDS', 3600, 31536000],
    ['OTP_CODE_LENGTH', 6, 8],
    ['OTP_TTL_SECONDS', 30, 1800],
    ['OTP_RESEND_SECONDS', 10, 1800],
    ['OTP_MAX_ATTEMPTS', 1, 20],
    ['OTP_RATE_LIMIT_WINDOW_SECONDS', 60, 86400],
    ['OTP_RATE_LIMIT_PER_PHONE', 1, 100],
    ['OTP_RATE_LIMIT_PER_IP', 1, 1000],
    ['OTP_RATE_LIMIT_PER_DEVICE', 1, 100],
    ['STAFF_LOGIN_RATE_LIMIT_PER_PHONE', 1, 100],
    ['STAFF_LOGIN_RATE_LIMIT_PER_IP', 1, 1000],
  ];
  for (const [name, minimum, maximum] of numericPolicies) {
    const value = Number(config[name]);
    if (!Number.isInteger(value) || value < minimum || value > maximum)
      throw new Error(
        `${name} must be an integer from ${minimum} to ${maximum}`,
      );
  }
  const maintenanceInterval = Number(
    config.PAYMENT_MAINTENANCE_INTERVAL_SECONDS ?? 60,
  );
  if (
    !Number.isInteger(maintenanceInterval) ||
    maintenanceInterval < 10 ||
    maintenanceInterval > 3600
  )
    throw new Error(
      'PAYMENT_MAINTENANCE_INTERVAL_SECONDS must be an integer from 10 to 3600',
    );
  const deliveryMaintenanceInterval = Number(
    config.DELIVERY_MAINTENANCE_INTERVAL_SECONDS ?? 60,
  );
  if (
    !Number.isInteger(deliveryMaintenanceInterval) ||
    deliveryMaintenanceInterval < 10 ||
    deliveryMaintenanceInterval > 3600
  )
    throw new Error(
      'DELIVERY_MAINTENANCE_INTERVAL_SECONDS must be an integer from 10 to 3600',
    );
  if (
    !['local', 'mobizon', 'autocall', 'unconfigured'].includes(
      String(config.OTP_PROVIDER_MODE ?? 'local'),
    )
  )
    throw new Error(
      'OTP_PROVIDER_MODE must be local, mobizon, autocall or unconfigured',
    );
  if (
    appEnv === 'production' &&
    (config.OTP_PROVIDER_MODE ?? 'local') === 'local'
  ) {
    throw new Error('OTP_PROVIDER_MODE=local is forbidden in production');
  }
  if (config.OTP_PROVIDER_MODE === 'autocall') {
    requireConfigured(config, 'OTP_PROVIDER_MODE=autocall', [
      'AUTOCALL_API_KEY',
    ]);
  }
  if (config.OTP_PROVIDER_MODE === 'mobizon') {
    requireConfigured(config, 'OTP_PROVIDER_MODE=mobizon', ['MOBIZON_API_KEY']);
    requireHttpsOutsideTests(config, appEnv, 'MOBIZON_API_URL');
  }
  const demoStaffPassword = String(config.DEMO_STAFF_PASSWORD ?? '').trim();
  if (
    demoStaffPassword &&
    (!['local', 'test'].includes(appEnv) ||
      (config.OTP_PROVIDER_MODE ?? 'local') !== 'local')
  )
    throw new Error(
      'Demo credentials are allowed only with local OTP in local/test',
    );
  if (demoStaffPassword && demoStaffPassword.length < 8)
    throw new Error('DEMO_STAFF_PASSWORD must contain at least 8 characters');
  for (const [name, modes] of [
    ['PAYMENT_PROVIDER_MODE', ['local', 'robokassa', 'unconfigured']],
    ['FISCALIZATION_PROVIDER_MODE', ['local', 'unconfigured']],
  ] as const) {
    const mode = String(config[name] ?? 'local');
    if (!(modes as readonly string[]).includes(mode))
      throw new Error(`${name} must be one of: ${modes.join(', ')}`);
    if (appEnv === 'production' && mode === 'local')
      throw new Error(`${name}=local is forbidden in production`);
  }
  if (config.PAYMENT_PROVIDER_MODE === 'robokassa')
    validateRobokassa(config, appEnv);
  if (
    !['local', 'yandex', 'unconfigured'].includes(
      String(config.DELIVERY_PROVIDER_MODE ?? 'local'),
    )
  )
    throw new Error(
      'DELIVERY_PROVIDER_MODE must be local, yandex or unconfigured',
    );
  if (
    appEnv === 'production' &&
    (config.DELIVERY_PROVIDER_MODE ?? 'local') === 'local'
  )
    throw new Error('DELIVERY_PROVIDER_MODE=local is forbidden in production');
  if (config.DELIVERY_PROVIDER_MODE === 'yandex')
    validateYandexDelivery(config, appEnv);
  if (
    !['true', 'false'].includes(
      String(config.DELIVERY_AUTO_DISPATCH || 'false'),
    )
  )
    throw new Error('DELIVERY_AUTO_DISPATCH must be true or false');
  if (
    !['local', 'unconfigured'].includes(
      String(config.PUSH_PROVIDER_MODE ?? 'local'),
    )
  )
    throw new Error('PUSH_PROVIDER_MODE must be local or unconfigured');
  if (appEnv === 'production' && config.PUSH_PROVIDER_MODE !== 'unconfigured')
    throw new Error('PUSH_PROVIDER_MODE=local is forbidden in production');
  if (
    (config.DELIVERY_PROVIDER_MODE ?? 'local') === 'local' &&
    (typeof config.DELIVERY_SIMULATOR_WEBHOOK_SECRET !== 'string' ||
      config.DELIVERY_SIMULATOR_WEBHOOK_SECRET.length < 32)
  )
    throw new Error(
      'DELIVERY_SIMULATOR_WEBHOOK_SECRET must contain at least 32 characters',
    );
  if (
    (config.PAYMENT_PROVIDER_MODE ?? 'local') === 'local' &&
    (typeof config.PAYMENT_SIMULATOR_WEBHOOK_SECRET !== 'string' ||
      config.PAYMENT_SIMULATOR_WEBHOOK_SECRET.length < 32)
  )
    throw new Error(
      'PAYMENT_SIMULATOR_WEBHOOK_SECRET must contain at least 32 characters',
    );
  if (appEnv === 'production') {
    if (String(config.DEMO_SEED_ENABLED ?? 'false').toLowerCase() === 'true')
      throw new Error('DEMO_SEED_ENABLED=true is forbidden in production');
    const forbiddenDefaults = new Set([
      'local-access-secret-change-before-deploy-32-bytes',
      'local-refresh-secret-change-before-deploy-32-bytes',
      'local-session-secret-change-before-deploy-32-bytes',
      'local-otp-hash-secret-change-before-deploy-32-bytes',
      '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f',
    ]);
    if (
      requiredSecrets.some((name) =>
        forbiddenDefaults.has(String(config[name])),
      )
    )
      throw new Error('Local development secrets are forbidden in production');
    const admins = [config.SUPER_ADMIN_PHONE_1, config.SUPER_ADMIN_PHONE_2];
    if (
      admins.some(
        (phone) =>
          typeof phone !== 'string' || !/^\+[1-9]\d{7,14}$/.test(phone),
      ) ||
      admins[0] === admins[1]
    ) {
      throw new Error(
        'Two distinct E.164 SUPER_ADMIN_PHONE values are required in production',
      );
    }
    if (
      new Set(requiredSecrets.map((name) => String(config[name]))).size !==
      requiredSecrets.length
    )
      throw new Error('Production secrets must be independent');
    for (const name of [
      'DATABASE_URL',
      'REDIS_URL',
      'S3_ENDPOINT',
      'S3_BUCKET',
      'S3_ACCESS_KEY_ID',
      'S3_SECRET_ACCESS_KEY',
    ])
      if (/REPLACE|PLACEHOLDER/i.test(String(config[name])))
        throw new Error(`${name} still contains a placeholder`);
    const corsOrigins = String(config.CORS_ORIGINS ?? '')
      .split(',')
      .map((origin) => origin.trim())
      .filter(Boolean);
    if (
      corsOrigins.length === 0 ||
      corsOrigins.some((origin) => {
        try {
          const parsed = new URL(origin);
          return (
            parsed.protocol !== 'https:' ||
            parsed.origin !== origin ||
            /REPLACE|PLACEHOLDER|\*/i.test(origin)
          );
        } catch {
          return true;
        }
      })
    )
      throw new Error('Production CORS_ORIGINS must be exact HTTPS origins');
    if (new URL(String(config.S3_ENDPOINT)).protocol !== 'https:')
      throw new Error('Production S3_ENDPOINT must use HTTPS');
    const databaseUrl = new URL(String(config.DATABASE_URL));
    const sslModes = databaseUrl.searchParams.getAll('sslmode');
    if (
      !['postgres:', 'postgresql:'].includes(databaseUrl.protocol) ||
      sslModes.length !== 1 ||
      !['require', 'verify-full'].includes(sslModes[0])
    )
      throw new Error(
        'Production DATABASE_URL must use PostgreSQL with sslmode=require or verify-full',
      );
    const redisUrl = new URL(String(config.REDIS_URL));
    if (redisUrl.protocol !== 'rediss:' || !redisUrl.password)
      throw new Error(
        'Production REDIS_URL must use rediss:// with authentication',
      );
  }

  return { ...config, APP_ENV: appEnv };
}
