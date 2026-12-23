export class AutocallError extends Error {
  constructor(
    /** HTTP status and provider reason, safe to log. */
    message: string,
    readonly status?: number,
    readonly reason = '',
  ) {
    super(message);
  }
}

/**
 * AutoCall SMS codes, https://autocall.kz/sms-otp
 * Fixed text from the AUTOCALL sender: "Код JanTok: 123456. Никому не
 * сообщайте". It needs no moderation. We check the code ourselves.
 */
export async function sendAutocallCode(
  phone: string,
  code: string,
  id: string,
  env: NodeJS.ProcessEnv = process.env,
) {
  const base = env.AUTOCALL_API_URL?.trim() || 'https://autocall.kz/api/v1';
  let response: Response;
  try {
    response = await fetch(`${base.replace(/\/$/, '')}/otp/sms`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.AUTOCALL_API_KEY ?? ''}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        number: phone,
        code,
        brand: 'JanTok',
        language: 'ru',
        custom_id: id,
        ttl: 300,
      }),
      signal: AbortSignal.timeout(10_000),
    });
  } catch (error) {
    throw new AutocallError(
      `AutoCall is unavailable (${error instanceof Error ? error.name : 'unknown'})`,
    );
  }
  if (response.ok) return;
  const body = await response.text().catch(() => '');
  // Only a machine-readable reason: the body may repeat the phone or code.
  const reason =
    /\b(country_not_allowed|number_blocked|too_many_requests|resend_too_soon|daily_limit|law_restricted|insufficient_\w+)\b/.exec(
      body,
    )?.[1] ?? '';
  throw new AutocallError(
    `HTTP ${response.status}${reason ? ` ${reason}` : ''}`,
    response.status,
    reason,
  );
}
