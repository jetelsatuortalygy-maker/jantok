import type { ReactNode } from "react";
import { formatDate } from "./dates";
import type { UiLocale } from "./navigation";
import styles from "./dashboard.module.css";

export type DashboardData = {
  generatedAt: string;
  customers: number;
  newCustomers: number;
  activeSubscriptions: number;
  revenue: { todayKzt: number; monthKzt: number; previousMonthKzt: number; byDay: Array<{ day: string; revenueKzt: number }> };
  delivery: { serviceDate: string; statuses: Record<string, number> };
  week: Array<{ serviceDate: string; count: number }>;
  attention: {
    deliveryProblems: number;
    deliveryProblemDate: string | null;
    openSupport: number;
    allergyChecks: number;
    paymentFailures: number;
    refundsWaiting: number;
    expiringSubscriptions: number;
  };
};

const copy = {
  ru: {
    attention: "Требует внимания", calm: "Всё спокойно: срочных дел нет.",
    deliveryProblems: "Доставка не состоялась", openSupport: "Обращения без ответа", allergyChecks: "Проверить аллергии", paymentFailures: "Ошибки оплаты сегодня", refundsWaiting: "Возвраты ждут решения", expiringSubscriptions: "Подписки закончатся за 7 дней",
    subscriptions: "Активные подписки", newCustomers: "Новые клиенты за 7 дней", totalCustomers: "всего клиентов", revenueToday: "Оплачено сегодня", revenueMonth: "Оплачено за 30 дней", previous: "к прошлым 30 дням",
    tonight: "Доставка сегодня вечером", mealDate: "рационы на", noDeliveries: "На сегодня доставок нет.", open: "Открыть доставку",
    preparing: "Готовятся", ready: "Готовы к передаче", onWay: "У курьера", delivered: "Доставлены", problem: "Проблема",
    revenueChart: "Оплаты за 30 дней", noRevenue: "За 30 дней оплат не было.", day: "День", amount: "Сумма", table: "Показать таблицей",
    week: "Рационы на неделю", weekHint: "сколько подписок кормим в каждый день", updated: "Обновлено",
  },
  kk: {
    attention: "Назар аудару керек", calm: "Бәрі тыныш: шұғыл істер жоқ.",
    deliveryProblems: "Жеткізу орындалмады", openSupport: "Жауапсыз өтініштер", allergyChecks: "Аллергияны тексеру", paymentFailures: "Бүгінгі төлем қателері", refundsWaiting: "Шешім күткен қайтарымдар", expiringSubscriptions: "7 күнде аяқталатын жазылымдар",
    subscriptions: "Белсенді жазылымдар", newCustomers: "7 күндегі жаңа клиенттер", totalCustomers: "барлық клиенттер", revenueToday: "Бүгін төленді", revenueMonth: "30 күнде төленді", previous: "алдыңғы 30 күнге қарағанда",
    tonight: "Бүгін кешкі жеткізу", mealDate: "рациондар күні:", noDeliveries: "Бүгін жеткізу жоқ.", open: "Жеткізуді ашу",
    preparing: "Дайындалуда", ready: "Беруге дайын", onWay: "Курьерде", delivered: "Жеткізілді", problem: "Мәселе",
    revenueChart: "30 күндегі төлемдер", noRevenue: "30 күнде төлем болған жоқ.", day: "Күн", amount: "Сома", table: "Кесте түрінде көрсету",
    week: "Аптадағы рациондар", weekHint: "әр күні қанша жазылымды тамақтандырамыз", updated: "Жаңартылды",
  },
  en: {
    attention: "Needs attention", calm: "All clear: nothing urgent.",
    deliveryProblems: "Failed deliveries", openSupport: "Unanswered requests", allergyChecks: "Allergy checks", paymentFailures: "Payment errors today", refundsWaiting: "Refunds awaiting a decision", expiringSubscriptions: "Subscriptions ending in 7 days",
    subscriptions: "Active subscriptions", newCustomers: "New customers in 7 days", totalCustomers: "customers in total", revenueToday: "Paid today", revenueMonth: "Paid in 30 days", previous: "vs previous 30 days",
    tonight: "Tonight's delivery", mealDate: "meals for", noDeliveries: "No deliveries today.", open: "Open delivery",
    preparing: "Preparing", ready: "Ready for pickup", onWay: "With courier", delivered: "Delivered", problem: "Problem",
    revenueChart: "Payments over 30 days", noRevenue: "No payments in 30 days.", day: "Day", amount: "Amount", table: "Show as table",
    week: "Meals for the week", weekHint: "subscriptions to feed each day", updated: "Updated",
  },
} as const;

const stages = [
  { key: "preparing", statuses: ["SCHEDULED", "LOCKED", "IN_PRODUCTION", "COOKED", "PACKING"] },
  { key: "ready", statuses: ["READY"] },
  { key: "onWay", statuses: ["DELIVERY_CREATED", "COURIER_ASSIGNED", "COURIER_PICKED_UP", "ON_THE_WAY", "ARRIVED"] },
  { key: "delivered", statuses: ["DELIVERED"] },
  { key: "problem", statuses: ["DELIVERY_FAILED", "NO_ANSWER"] },
] as const;

/** Upper bound of the chart scale: 1, 2, 2.5 or 5 times a power of ten. */
function niceMax(value: number) {
  const power = 10 ** Math.floor(Math.log10(Math.max(1, value)));
  return ([1, 2, 2.5, 5, 10].find((step) => step * power >= value) ?? 10) * power;
}

export function Dashboard({ data, locale, canOpen, onOpen }: { data: DashboardData; locale: UiLocale; canOpen: (section: string) => boolean; onOpen: (section: string, date?: string) => void }) {
  const t = copy[locale];
  const number = (value: number) => value.toLocaleString("ru-RU");
  const money = (value: number) => `${number(value)} ₸`;
  const date = (day: string, options: Intl.DateTimeFormatOptions) => formatDate(new Date(`${day}T00:00:00Z`), locale, { ...options, timeZone: "UTC" });
  const dayMonth = (day: string) => date(day, { day: "numeric", month: "short" });

  const { attention, revenue, delivery } = data;
  const alerts: Array<[string, number, string, string?]> = [
    [t.deliveryProblems, attention.deliveryProblems, "deliveries", attention.deliveryProblemDate ?? undefined],
    [t.openSupport, attention.openSupport, "support"],
    [t.allergyChecks, attention.allergyChecks, "tasks"],
    [t.paymentFailures, attention.paymentFailures, "payments"],
    [t.refundsWaiting, attention.refundsWaiting, "refunds"],
    [t.expiringSubscriptions, attention.expiringSubscriptions, "subscriptions"],
  ];
  const active = alerts.filter(([, count]) => count > 0);
  const change = revenue.previousMonthKzt > 0 ? Math.round((revenue.monthKzt / revenue.previousMonthKzt - 1) * 100) : undefined;

  const metric = (section: string, label: string, value: string, note?: string) => {
    const content = <><small>{label}</small><strong>{value}</strong><span>{note}</span></>;
    return canOpen(section) ? <button key={label} className={styles.metric} onClick={() => onOpen(section)}>{content}</button> : <div key={label} className={styles.metric}>{content}</div>;
  };

  const counts = stages.map((stage) => ({ ...stage, count: stage.statuses.reduce((sum, status) => sum + (delivery.statuses[status] ?? 0), 0) }));
  const total = counts.reduce((sum, stage) => sum + stage.count, 0);

  return <div className={styles.dashboard}>
    <section className={styles.attention} aria-label={t.attention}>
      <h2>{t.attention}</h2>
      {active.length ? <ul>{active.map(([label, count, section, day]) => {
        const content: ReactNode = <><b>{number(count)}</b><span>{label}</span></>;
        return <li key={label}>{canOpen(section) ? <button onClick={() => onOpen(section, day)}>{content}<i aria-hidden="true">→</i></button> : <div>{content}</div>}</li>;
      })}</ul> : <p>{t.calm}</p>}
    </section>

    <section className={styles.metrics}>
      {metric("subscriptions", t.subscriptions, number(data.activeSubscriptions))}
      {metric("customers", t.newCustomers, number(data.newCustomers), `${t.totalCustomers}: ${number(data.customers)}`)}
      {metric("payments", t.revenueToday, money(revenue.todayKzt))}
      {metric("payments", t.revenueMonth, money(revenue.monthKzt), change === undefined ? undefined : `${change > 0 ? "+" : change < 0 ? "−" : ""}${Math.abs(change)}% ${t.previous}`)}
    </section>

    <section className={styles.panel}>
      <header><h2>{t.tonight}</h2><span>{t.mealDate} {date(delivery.serviceDate, { day: "numeric", month: "long" })}</span></header>
      {total ? <>
        <div className={styles.progress} aria-hidden="true">{counts.filter((stage) => stage.count).map((stage) => <i key={stage.key} className={styles[stage.key]} style={{ flexGrow: stage.count }} />)}</div>
        <dl className={styles.stages}>{counts.filter((stage) => stage.key !== "problem" || stage.count).map((stage) => <div key={stage.key}><dt><i className={styles[stage.key]} aria-hidden="true" />{t[stage.key]}</dt><dd>{number(stage.count)}</dd></div>)}</dl>
      </> : <p>{t.noDeliveries}</p>}
      {canOpen("deliveries") && <button className={styles.link} onClick={() => onOpen("deliveries", delivery.serviceDate)}>{t.open} →</button>}
    </section>

    <section className={styles.panel}>
      <header><h2>{t.week}</h2><span>{t.weekHint}</span></header>
      <ol className={styles.week}>{data.week.map((entry) => <li key={entry.serviceDate}><small>{date(entry.serviceDate, { weekday: "short" })}</small><b>{number(entry.count)}</b><span>{dayMonth(entry.serviceDate)}</span></li>)}</ol>
    </section>

    <RevenueChart title={t.revenueChart} empty={t.noRevenue} labels={[t.day, t.amount, t.table]} rows={revenue.byDay} money={money} number={number} dayMonth={dayMonth} />

    <p className={styles.updated}>{t.updated}: {formatDate(new Date(data.generatedAt), locale, { hour: "2-digit", minute: "2-digit", timeZone: "Asia/Almaty" })}</p>
  </div>;
}

function RevenueChart({ title, empty, labels, rows, money, number, dayMonth }: { title: string; empty: string; labels: [string, string, string]; rows: Array<{ day: string; revenueKzt: number }>; money: (value: number) => string; number: (value: number) => string; dayMonth: (day: string) => string }) {
  const highest = Math.max(0, ...rows.map((row) => row.revenueKzt));
  const max = niceMax(highest);
  return <section className={`${styles.panel} ${styles.wide}`}>
    <header><h2>{title}</h2></header>
    {highest === 0 ? <p>{empty}</p> : <>
      <div className={styles.chart}>
        <div className={styles.axis} aria-hidden="true"><span>{number(max)}</span><span>{number(max / 2)}</span><span>0</span></div>
        <ol className={styles.bars}>{rows.map((row, index) => <li key={row.day} aria-label={`${dayMonth(row.day)}: ${money(row.revenueKzt)}`}>
          <i style={{ height: `${row.revenueKzt / max * 100}%` }} />
          <span className={styles.tip} data-side={index < 3 ? "left" : index > rows.length - 4 ? "right" : undefined}><b>{money(row.revenueKzt)}</b>{dayMonth(row.day)}</span>
          {(rows.length - 1 - index) % 7 === 0 && <small>{dayMonth(row.day)}</small>}
        </li>)}</ol>
      </div>
      <details className={styles.table}><summary>{labels[2]}</summary><table><thead><tr><th>{labels[0]}</th><th>{labels[1]}</th></tr></thead><tbody>{rows.filter((row) => row.revenueKzt > 0).map((row) => <tr key={row.day}><td>{dayMonth(row.day)}</td><td>{money(row.revenueKzt)}</td></tr>)}</tbody></table></details>
    </>}
  </section>;
}
