import { useCallback, useEffect, useState } from "react";
import { formatDate } from "./dates";
import type { UiLocale } from "./navigation";
import styles from "./page.module.css";

type Line = { id: string; itemCode: string; plannedQuantity: number; portionKey: string; itemSnapshot?: { nameRu?: string; translations?: Array<{ locale: string; name: string }> }; restrictions?: { allergens: string[]; removed: string[]; added: string[] } };
type Need = { id: string; requiredQuantity: string | number; canonicalUnit: string; ingredient?: { nameRu?: string } };
type Plan = { id: string; kind: string; status: string; createdAt: string; lines: Line[]; ingredientNeeds: Need[] };

const units: Record<string, string> = { g: "г", kg: "кг", ml: "мл", l: "л", pcs: "шт." };

const copy = {
  ru: { date: "Рационы на", build: "Рассчитать план", rebuild: "Пересчитать план", building: "Считаем…", loading: "Загружаем план…", empty: "План на этот день ещё не рассчитан", emptyHint: "Нажмите «Рассчитать план»: система соберёт порции из оплаченных заказов.", noOrders: "На этот день нет оплаченных заказов, готовить нечего.", unsafe: "План не рассчитан: в одном из заказов блюдо не прошло проверку на аллергены или состав. Уточните выбор у клиента и рассчитайте снова.", dishes: "Что готовить", products: "Сколько нужно продуктов", dish: "Блюдо", portions: "Порций", product: "Продукт", quantity: "Количество", calculated: "Рассчитан", total: "Всего порций", retry: "Не удалось загрузить план", grams: "г", allergy: "Аллергия", without: "Без", extra: "Добавить" },
  kk: { date: "Рациондар күні", build: "Жоспарды есептеу", rebuild: "Жоспарды қайта есептеу", building: "Есептелуде…", loading: "Жоспар жүктелуде…", empty: "Бұл күнге жоспар әлі есептелмеген", emptyHint: "«Жоспарды есептеу» түймесін басыңыз: жүйе төленген тапсырыстардан порцияларды жинайды.", noOrders: "Бұл күнге төленген тапсырыс жоқ.", unsafe: "Жоспар есептелмеді: бір тапсырыстағы тағам аллерген немесе құрам тексеруінен өтпеді. Клиентпен нақтылап, қайта есептеңіз.", dishes: "Не дайындау керек", products: "Қанша өнім керек", dish: "Тағам", portions: "Порция", product: "Өнім", quantity: "Мөлшері", calculated: "Есептелді", total: "Барлық порция", retry: "Жоспар жүктелмеді", grams: "г", allergy: "Аллергия", without: "Қоспау", extra: "Қосу" },
  en: { date: "Meals for", build: "Calculate plan", rebuild: "Recalculate plan", building: "Calculating…", loading: "Loading plan…", empty: "No plan for this day yet", emptyHint: "Press “Calculate plan” to collect portions from paid orders.", noOrders: "There are no paid orders for this day.", unsafe: "Plan not calculated: a dish in one of the orders failed the allergen or recipe check. Clarify the choice with the customer and calculate again.", dishes: "What to cook", products: "Products needed", dish: "Dish", portions: "Portions", product: "Product", quantity: "Quantity", calculated: "Calculated", total: "Total portions", retry: "Could not load the plan", grams: "g", allergy: "Allergy", without: "Without", extra: "Add" },
} as const;

export function KitchenPlan({ locale, date, onDateChange, call, onError }: { locale: UiLocale; date: string; onDateChange: (date: string) => void; call: (path: string, init?: RequestInit) => Promise<unknown>; onError: (message: string) => void }) {
  const t = copy[locale];
  const [loaded, setLoaded] = useState<{ date: string; plan?: Plan; failed?: boolean }>();
  const [building, setBuilding] = useState(false);

  const fetchPlan = useCallback(async () => {
    try {
      const plans = await call(`/staff/kitchen/production?date=${date}`) as Plan[];
      return { date, plan: plans.find((plan) => plan.status !== "CANCELLED") };
    } catch {
      return { date, failed: true };
    }
  }, [call, date]);
  useEffect(() => {
    let active = true;
    void fetchPlan().then((result) => { if (active) setLoaded(result); });
    return () => { active = false; };
  }, [fetchPlan]);

  async function build() {
    setBuilding(true);
    onError("");
    try {
      await call("/staff/kitchen/production/revisions", { method: "POST", body: JSON.stringify({ serviceDate: date, kind: "FORECAST", idempotencyKey: `admin-plan-${crypto.randomUUID()}` }) });
      setLoaded(await fetchPlan());
    } catch (error) {
      const message = error instanceof Error ? error.message : "";
      const unsafe = /SAFE|ALLERG|REVIEW_REQUIRED|ADDON_DECISION/.test(String((error as { code?: string } | null)?.code));
      onError(unsafe ? t.unsafe : message.startsWith("No payable") ? t.noOrders : message || t.retry);
    } finally {
      setBuilding(false);
    }
  }

  const plan = loaded?.date === date ? loaded.plan : undefined;
  const dishName = (line: Line) => {
    const names = line.itemSnapshot?.translations;
    return names?.find((item) => item.locale === locale)?.name ?? names?.find((item) => item.locale === "ru")?.name ?? line.itemSnapshot?.nameRu ?? line.itemCode;
  };
  // Lines stay separate: the same dish with another weight or restriction is cooked apart.
  const lines = [...(plan?.lines ?? [])].sort((left, right) => dishName(left).localeCompare(dishName(right), "ru") || right.plannedQuantity - left.plannedQuantity);
  const weight = (line: Line) => /^weight:(\d+(?:\.\d+)?)$/.exec(line.portionKey)?.[1];
  const notes = (line: Line) => ([["allergy", line.restrictions?.allergens], ["without", line.restrictions?.removed], ["extra", line.restrictions?.added]] as const).filter(([, items]) => items?.length);

  return <section className={styles.kitchen}>
    <div className={styles.kitchenBar}>
      <label>{t.date}<input type="date" value={date} onChange={(event) => { if (event.target.value) onDateChange(event.target.value); }} /></label>
      <button onClick={() => void build()} disabled={building}>{building ? t.building : plan ? t.rebuild : t.build}</button>
      {plan && <span>{t.calculated}: {formatDate(new Date(plan.createdAt), locale, { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit", timeZone: "Asia/Almaty" })}</span>}
    </div>
    {loaded?.date !== date ? <div className={styles.emptyState}><p>{t.loading}</p></div>
      : loaded.failed ? <div className={styles.emptyState}><h3>{t.retry}</h3></div>
      : !plan ? <div className={styles.emptyState}><h3>{t.empty}</h3><p>{t.emptyHint}</p></div>
      : <div className={styles.kitchenTables}>
        <article><h2>{t.dishes}</h2><table><thead><tr><th>{t.dish}</th><th>{t.portions}</th></tr></thead><tbody>{lines.map((line) => <tr key={line.id}><td>{dishName(line)}{weight(line) && <small> · {Math.round(Number(weight(line)))} {t.grams}</small>}{notes(line).map(([kind, items]) => <em key={kind} data-kind={kind}>{t[kind]}: {[...new Set(items)].join(", ")}</em>)}</td><td>{line.plannedQuantity.toLocaleString("ru-RU")}</td></tr>)}</tbody><tfoot><tr><td>{t.total}</td><td>{lines.reduce((sum, line) => sum + line.plannedQuantity, 0).toLocaleString("ru-RU")}</td></tr></tfoot></table></article>
        <article><h2>{t.products}</h2><table><thead><tr><th>{t.product}</th><th>{t.quantity}</th></tr></thead><tbody>{plan.ingredientNeeds.map((need) => <tr key={need.id}><td>{need.ingredient?.nameRu ?? "—"}</td><td>{Number(need.requiredQuantity).toLocaleString("ru-RU", { maximumFractionDigits: 1 })} {locale === "en" ? need.canonicalUnit : units[need.canonicalUnit.toLowerCase()] ?? need.canonicalUnit}</td></tr>)}</tbody></table></article>
      </div>}
  </section>;
}
