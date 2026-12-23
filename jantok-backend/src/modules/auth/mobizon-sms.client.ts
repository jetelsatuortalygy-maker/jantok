export class MobizonError extends Error {
  constructor(
    message: string,
    /** Mobizon response code, or undefined for network/HTTP failures. */
    readonly code?: number,
    /** Rejected request fields, only for code 1. */
    readonly fields: string[] = [],
  ) {
    super(message);
  }
}

type MobizonResponse = { code?: number; data?: unknown; message?: string };

export type MobizonSendResult = {
  campaignId?: string;
  messageId?: string;
  /** The campaign waits for Mobizon moderation and is not delivered yet. */
  awaitingModeration: boolean;
  /** Mobizon refused our sender name, so its shared one was used. */
  senderRejected: boolean;
};

/**
 * Mobizon HTTP API, https://mobizon.kz/help/api-docs/sms-api
 * The key travels in the query string, so request URLs must never be logged.
 */
export class MobizonSmsClient {
  constructor(
    private readonly options: {
      apiKey: string;
      sender?: string;
      baseUrl?: string;
      timeoutMs?: number;
    },
  ) {}

  static fromEnvironment(env: NodeJS.ProcessEnv = process.env) {
    return new MobizonSmsClient({
      apiKey: env.MOBIZON_API_KEY ?? '',
      sender: env.MOBIZON_SENDER?.trim() || undefined,
      baseUrl: env.MOBIZON_API_URL?.trim() || undefined,
    });
  }

  async send(phone: string, text: string): Promise<MobizonSendResult> {
    const fields = {
      // Mobizon expects the international number as digits without "+".
      recipient: phone.replace(/\D/g, ''),
      text,
      // Shortest validity Mobizon accepts, minutes.
      'params[validity]': '60',
    };
    const method = 'message/sendsmsmessage';
    let senderRejected = false;
    let response: unknown;
    if (this.options.sender) {
      try {
        response = await this.call(method, {
          ...fields,
          from: this.options.sender,
        });
      } catch (error) {
        // A sender still in moderation must not block sign-up.
        if (!(error instanceof MobizonError && error.fields.includes('from')))
          throw error;
        senderRejected = true;
      }
    }
    if (!this.options.sender || senderRejected)
      response = await this.call(method, fields);
    const data = response as {
      campaignId?: unknown;
      messageId?: unknown;
      status?: unknown;
    };
    return {
      campaignId: data?.campaignId ? String(data.campaignId) : undefined,
      messageId: data?.messageId ? String(data.messageId) : undefined,
      awaitingModeration: Number(data?.status) === 1,
      senderRejected,
    };
  }

  async balance() {
    const data = (await this.call('user/getownbalance', {})) as {
      balance?: unknown;
      currency?: unknown;
    };
    return {
      balance: Number(data?.balance ?? 0),
      currency: String(data?.currency ?? ''),
    };
  }

  private async call(method: string, fields: Record<string, string>) {
    const base = this.options.baseUrl ?? 'https://api.mobizon.kz';
    const query = new URLSearchParams({
      output: 'json',
      api: 'v1',
      apiKey: this.options.apiKey,
    });
    let status: number;
    let body: MobizonResponse;
    try {
      const response = await fetch(
        `${base.replace(/\/$/, '')}/service/${method}?${query}`,
        {
          method: 'POST',
          body: new URLSearchParams(fields),
          signal: AbortSignal.timeout(this.options.timeoutMs ?? 10_000),
        },
      );
      status = response.status;
      body = (await response.json()) as MobizonResponse;
    } catch (error) {
      // Only the error name: fetch errors may carry the URL with the key.
      throw new MobizonError(
        `Mobizon is unavailable (${error instanceof Error ? error.name : 'unknown'})`,
      );
    }
    if (body?.code !== 0)
      throw new MobizonError(
        body?.message || `Mobizon rejected the request (HTTP ${status})`,
        body?.code,
        body?.code === 1 && body.data && typeof body.data === 'object'
          ? Object.keys(body.data)
          : [],
      );
    return body.data;
  }
}
