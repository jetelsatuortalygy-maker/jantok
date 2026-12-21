"use client";

import { useCallback, useEffect, useState } from "react";
import styles from "./delivery-courier.module.css";

export type CourierPanelContext = {
  call: (path: string, init?: RequestInit) => Promise<unknown>;
  onChanged: () => Promise<void>;
};

type CourierState = {
  provider: string;
  autoDispatch: boolean;
  status: string;
  version: number;
  attempt: null | {
    provider: string;
    reference: string | null;
    providerStatus: string | null;
    active: boolean;
    courier: { name?: string; car?: string; phone?: string } | null;
    tracking: { url?: string } | null;
    eta: { eta?: string } | null;
    price?: number;
    currency?: string;
    error?: string;
  };
  orderError: string | null;
};

type Quote = { price: number; currency: string; etaMinutes?: number; distanceMeters?: number };
type Cancellation = { state: "free" | "paid" | "unavailable"; price?: number };

const providerStatusText: Record<string, string> = {
  new: "Заявка создана",
  estimating: "Яндекс считает стоимость",
  ready_for_approval: "Заявка ждёт подтверждения",
  accepted: "Заявка подтверждена",
  performer_lookup: "Ищем курьера",
  performer_draft: "Ищем курьера",
  performer_found: "Курьер едет на кухню",
  pickup_arrived: "Курьер на кухне",
  ready_for_pickup_confirmation: "Курьер на кухне",
  pickuped: "Курьер забрал заказ",
  delivery_arrived: "Курьер у клиента",
  ready_for_delivery_confirmation: "Курьер у клиента",
  delivered: "Доставлено",
  delivered_finish: "Доставлено",
  performer_not_found: "Курьер не нашёлся",
  estimating_failed: "Яндекс не смог рассчитать доставку",
  failed: "Ошибка заявки",
  cancelled: "Заявка отменена",
  cancelled_with_payment: "Заявка отменена платно",
  cancelled_by_taxi: "Курьер отказался",
  returning: "Курьер везёт заказ обратно",
  return_arrived: "Курьер вернулся на кухню",
  returned: "Заказ возвращён",
  returned_finish: "Заказ возвращён",
};

const beforePickup = ["DELIVERY_CREATED", "COURIER_ASSIGNED"];
const onTheRoad = [...beforePickup, "COURIER_PICKED_UP", "ON_THE_WAY", "ARRIVED"];

const money = (value: number, currency = "KZT") =>
  `${value.toLocaleString("ru-RU", { maximumFractionDigits: 0 })} ${currency === "KZT" ? "₸" : currency}`;

const clock = (value: string) =>
  new Intl.DateTimeFormat("ru-RU", { timeZone: "Asia/Almaty", hour: "2-digit", minute: "2-digit" }).format(new Date(value));

/** Price, courier order and tracking link of one delivery. */
export function CourierPanel({ deliveryId, refreshKey, call, onChanged }: CourierPanelContext & { deliveryId: string; refreshKey: string }) {
  const [state, setState] = useState<CourierState>();
  const [quote, setQuote] = useState<Quote>();
  const [cancellation, setCancellation] = useState<Cancellation>();
  const [link, setLink] = useState("");
  const [busy, setBusy] = useState("");
  const [error, setError] = useState("");
  const base = `/staff/daily-orders/${deliveryId}/courier`;

  const refresh = useCallback(async () => {
    try {
      setState((await call(base)) as CourierState);
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "Не удалось загрузить данные о курьере.");
    }
  }, [base, call]);

  // refreshKey changes when the board sees a new status of this delivery.
  useEffect(() => {
    const first = setTimeout(() => void refresh(), 0);
    const timer = setInterval(() => {
      if (document.visibilityState === "visible") void refresh();
    }, 15000);
    return () => { clearTimeout(first); clearInterval(timer); };
  }, [refresh, refreshKey]);

  async function run(name: string, action: () => Promise<void>, changes = true) {
    setBusy(name);
    setError("");
    try {
      await action();
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "Не удалось выполнить действие.");
    }
    if (changes) {
      await refresh();
      await onChanged();
    }
    setBusy("");
  }

  const post = (path: string, body: unknown = {}) => call(`${base}${path}`, { method: "POST", body: JSON.stringify(body) });

  if (!state) return <div className={styles.panel}><h3>Курьер</h3><p className={styles.muted}>{error || "Загружаем…"}</p></div>;

  const { attempt } = state;
  const connected = state.provider !== "UNCONFIGURED";
  const ready = state.status === "READY";
  const active = attempt?.active ? attempt : null;
  const manual = active?.provider === "MANUAL";
  const failure = active ? active.error : (attempt?.error ?? state.orderError);
  const url = active?.tracking?.url;

  return <div className={styles.panel}>
    <h3>Курьер</h3>
    {active && <p className={styles.status}>{manual ? "Курьер вызван вручную" : providerStatusText[active.providerStatus ?? ""] ?? "Заявка отправлена"}</p>}
    {active?.courier && <p>{[active.courier.name, active.courier.car].filter(Boolean).join(" · ")}{active.courier.phone && <> · <a href={`tel:${active.courier.phone}`}>{active.courier.phone.replace(",", " доб. ")}</a></>}</p>}
    {active?.eta?.eta && <p>У клиента около {clock(active.eta.eta)}</p>}
    {active?.price !== undefined && <p>Стоимость: {money(active.price, active.currency)}</p>}
    {url && <a className={styles.link} href={url} target="_blank" rel="noopener noreferrer">Открыть карту курьера</a>}
    {failure && <p className={styles.error}>{failure}</p>}

    {ready && connected && <div className={styles.actions}>
      <button type="button" disabled={Boolean(busy)} onClick={() => run("quote", async () => setQuote((await post("/quote")) as Quote), false)}>{busy === "quote" ? "Считаем…" : "Рассчитать цену"}</button>
      <button type="button" className={styles.primary} disabled={Boolean(busy)} onClick={() => run("order", async () => { await post("/order"); setQuote(undefined); })}>{busy === "order" ? "Вызываем…" : quote ? `Вызвать за ${money(quote.price, quote.currency)}` : "Вызвать курьера"}</button>
    </div>}
    {ready && quote && <p className={styles.muted}>{[quote.distanceMeters ? `${(quote.distanceMeters / 1000).toFixed(1)} км` : "", quote.etaMinutes ? `курьер приедет примерно за ${Math.round(quote.etaMinutes)} мин` : ""].filter(Boolean).join(", ")}</p>}
    {ready && !connected && <p className={styles.muted}>Яндекс Доставка не подключена. Вызовите курьера в приложении Яндекса и вставьте ссылку ниже.</p>}
    {!ready && !active && !onTheRoad.includes(state.status) && state.status !== "DELIVERED" && <p className={styles.muted}>Вызвать курьера можно, когда заказ в статусе «Готов к передаче».</p>}

    {(ready || active) && <form className={styles.linkForm} onSubmit={(event) => { event.preventDefault(); void run("link", async () => { await call(`${base}/link`, { method: "PUT", body: JSON.stringify({ url: link.trim() }) }); setLink(""); }); }}>
      <label htmlFor={`courier-link-${deliveryId}`}>Ссылка на отслеживание</label>
      <div>
        <input id={`courier-link-${deliveryId}`} type="url" required pattern="https://.+" placeholder="https://" value={link} onChange={(event) => setLink(event.target.value)} />
        <button type="submit" disabled={Boolean(busy) || !link.trim()}>{url ? "Заменить" : "Сохранить"}</button>
      </div>
      <small>Клиент увидит её в профиле и на экране доставки.</small>
    </form>}

    {manual && <button type="button" className={styles.primary} disabled={Boolean(busy)} onClick={() => run("delivered", async () => {
      await call(`/staff/daily-orders/${deliveryId}/transitions`, { method: "POST", body: JSON.stringify({ to: "DELIVERED", expectedVersion: state.version, idempotencyKey: `delivered:${deliveryId}:${state.version}`, reason: "Доставка подтверждена в админке" }) });
    })}>Отметить доставленным</button>}

    {active && beforePickup.includes(state.status) && !cancellation && <button type="button" className={styles.danger} disabled={Boolean(busy)} onClick={() => run("cancellation", async () => setCancellation((await call(`${base}/cancellation`)) as Cancellation), false)}>Отменить курьера</button>}
    {active && cancellation && <div className={styles.confirm}>
      <p>{cancellation.state === "unavailable" ? "Яндекс уже не разрешает отмену." : cancellation.state === "paid" ? `Отмена платная${cancellation.price ? `: ${money(cancellation.price)}` : ""}.` : "Отмена бесплатная."}</p>
      <div className={styles.actions}>
        {cancellation.state !== "unavailable" && <button type="button" className={styles.danger} disabled={Boolean(busy)} onClick={() => run("cancel", async () => { const acceptPaid = cancellation.state === "paid"; setCancellation(undefined); await post("/cancel", { acceptPaid }); })}>Да, отменить</button>}
        <button type="button" onClick={() => setCancellation(undefined)}>Не отменять</button>
      </div>
    </div>}
    {error && <p className={styles.error} role="alert">{error}</p>}
  </div>;
}
