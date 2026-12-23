import { roleName } from "./roles";

export type StaffColumn = { key: string; label: string; kind?: "status" | "money" | "date" | "number" | "image" };

const col = (key: string, label: string, kind?: StaffColumn["kind"]): StaffColumn => ({ key, label, kind });

// Table order and headings follow the employee-panel PDF. Values always come
// from the API; an unavailable field is shown as an em dash.
export const staffColumns: Record<string, StaffColumn[]> = {
  meals: [col("photoUrl", "Фото", "image"), col("mealName", "Блюдо"), col("mealType", "Приём пищи"), col("active", "В меню", "status"), col("compositionVerified", "Состав проверен"), col("caloriesKcal", "ккал", "number"), col("nutritionSummary", "Б / Ж / У, г")],
  customers: [col("customerFullName", "Клиент"), col("phone", "Телефон"), col("status", "Аккаунт", "status"), col("subscriptionStatus", "Подписка", "status"), col("allergySummary", "Аллергии"), col("createdAt", "Регистрация", "date")],
  menus: [col("serviceDate", "День питания", "date"), col("status", "Статус", "status"), col("_count.options", "Блюд на выбор", "number"), col("publishedAt", "Опубликовано", "date")],
  exports: [col("createdAt", "Создан", "date"), col("reportType", "Отчёт"), col("format", "Формат"), col("status", "Статус", "status"), col("rowCount", "Строк", "number"), col("expiresAt", "Хранится до", "date")],
  subscriptions: [col("household.owner.firstName", "Клиент"), col("status", "Статус", "status"), col("summary.paidDays", "Оплачено", "number"), col("summary.deliveredDays", "Доставлено", "number"), col("summary.remainingDays", "Осталось", "number"), col("currentEndDate", "До", "date")],
  tasks: [col("member.firstName", "Участник"), col("type", "Задача"), col("status", "Статус", "status"), col("createdAt", "Создана", "date")],
  inventory: [col("ingredient.nameRu", "Ингредиент"), col("ingredient.inventoryUnit", "Ед."), col("storageLocation.name", "Хранение"), col("supplier.name", "Поставщик"), col("onHandQuantity", "Факт", "number"), col("availableQuantity", "Доступно", "number"), col("forecast", "Прогноз по плану")],
  purchases: [col("number", "Заявка"), col("supplier.name", "Поставщик"), col("status", "Статус", "status"), col("orderedAt", "Отправлена", "date"), col("receivedAt", "Принята", "date")],
  suppliers: [col("name", "Поставщик"), col("contactName", "Контактное лицо"), col("phone", "Телефон"), col("active", "Статус", "status")],
  deliveries: [col("serviceDate", "Дата", "date"), col("addressSnapshot.address", "Адрес"), col("slotSnapshot.label", "Интервал"), col("status", "Статус", "status"), col("dispatchAt", "Передача", "date")],
  support: [col("ticketNumber", "№"), col("ownerName", "Клиент"), col("reason", "Причина"), col("status", "Статус", "status"), col("lastMessageAt", "Обновлено", "date"), col("staffUnread", "Новых", "number")],
  reviews: [col("mealName", "Блюдо"), col("rating", "Оценка", "number"), col("comment", "Текст"), col("createdAt", "Дата", "date"), col("status", "Статус", "status")],
  addons: [col("nameRu", "Товар"), col("category.nameRu", "Категория"), col("priceKzt", "Цена, ₸", "money"), col("allergens", "Аллергены"), col("active", "Публикация", "status")],
  notifications: [col("eventCode", "Шаблон"), col("locale", "Язык"), col("version", "Версия"), col("status", "Статус", "status"), col("titleTemplate", "Заголовок")],
  payments: [col("customerName", "Клиент"), col("amountKzt", "Сумма", "money"), col("paymentMethodName", "Способ"), col("status", "Статус", "status"), col("receiptStatus", "Чек"), col("createdAt", "Время", "date")],
  refunds: [col("createdAt", "Время", "date"), col("customerName", "Клиент"), col("refundTotal", "Сумма", "money"), col("status", "Статус", "status")],
  promocodes: [col("code", "Код"), col("discount", "Скидка"), col("validFrom", "Начало", "date"), col("validTo", "Конец", "date"), col("totalUseLimit", "Лимит", "number"), col("status", "Статус", "status")],
  employees: [col("employeeName", "Сотрудник"), col("phone", "Телефон"), col("roleNames", "Роль"), col("passwordState", "Пароль"), col("status", "Статус", "status"), col("updatedAt", "Последнее изменение", "date")],
  audit: [col("occurredAt", "Время", "date"), col("actorName", "Сотрудник"), col("entityType", "Раздел"), col("action", "Действие"), col("reason", "Причина")],
  settings: [col("groupCode", "Раздел"), col("key", "Условие"), col("version", "Версия", "number"), col("status", "Статус", "status"), col("effectiveAt", "Действует с", "date")],
};

const statusRu: Record<string, string> = {
  SUSPENDED: "Доступ закрыт", ACTIVE: "Активен", APPROVED: "Действует", PUBLISHED: "Опубликован",
  WARNING_STOCK: "С предупреждениями", LOW_STOCK: "Ниже порога",
  DRAFT: "Черновик", DEMO: "Тестовый", RETIRED: "Завершён", HIDDEN: "Скрыт", EXPIRED: "Истёк", PAID: "Оплачено", PENDING: "Ожидание",
  PAUSED: "На паузе", PENDING_PAYMENT: "Ждёт оплаты", BLOCKED: "Заблокирован", CLOSED: "Закрыто", RESOLVED: "Решено",
  ORDERED: "Заказана", PARTIALLY_RECEIVED: "Принята частично", RECEIVED: "Принята",
  OPEN: "Новое", WAITING_FOR_SUPPORT: "В работе", WAITING_FOR_CUSTOMER: "Ждёт клиента",
  IN_PROGRESS: "В работе", READY: "Готово", COMPLETED: "Завершено",
  DELIVERED: "Доставлено", FAILED: "Ошибка", CANCELLED: "Отменено",
  UNKNOWN: "Неизвестно", INVITED: "Приглашён", DISABLED: "Отключён",
  SENT: "Отправлено", QUEUED: "В очереди", TRUE: "Опубликован", FALSE: "Черновик",
  PRODUCTION: "Расход при приготовлении", RECEIPT: "Приёмка", WASTE: "Списание",
  TRANSFER: "Перемещение", CORRECTION: "Корректировка", RETURN: "Возврат",
  CAPTURED: "Оплачено", CREATED: "Создан", AUTHORIZED: "Ожидаем подтверждение",
  DECLINED: "Отклонено", REQUESTED: "На рассмотрении", SUCCEEDED: "Возврат выполнен",
  ERROR: "Ошибка, нужна помощь", REFUNDED: "Возвращено",
  SCHEDULED: "Запланирован", IN_PRODUCTION: "Готовится", PACKING: "Упаковывается",
  DELIVERY_CREATED: "Курьер вызван", COURIER_ASSIGNED: "Курьер назначен",
  COURIER_PICKED_UP: "Курьер забрал заказ", ON_THE_WAY: "В пути", ARRIVED: "Курьер прибыл",
};
const reportRu: Record<string, string> = {
  FINANCIAL: "Финансы", KITCHEN: "Кухня", INVENTORY: "Склад", CUSTOMERS: "Клиенты",
  SUBSCRIPTIONS: "Подписки", DELIVERY: "Доставка", WASTE: "Списания", MEALS: "Блюда",
};
const reasonRu: Record<string, string> = {
  NOT_DELIVERED: "Доставка не состоялась", LATE: "Опоздание", DAMAGED: "Повреждено",
  TASTE: "Качество блюда", WRONG_MEAL: "Неверное блюдо", OTHER: "Другое",
  POSITIVE_FEEDBACK: "Благодарность",
};

const objectAt = (row: Record<string, unknown>, key: string): unknown =>
  key.split(".").reduce<unknown>((value, part) => value && typeof value === "object" ? (value as Record<string, unknown>)[part] : undefined, row);

export function staffValue(row: Record<string, unknown>, key: string, locale = "ru"): unknown {
  if (key === "nutritionSummary") return [row.proteinGrams, row.fatGrams, row.carbGrams].map(value => Number(value ?? 0).toLocaleString(locale, {maximumFractionDigits: 1})).join(" / ");
  if (key === "questionnaireState") return objectAt(row, "profile.questionnaireCompletedAt") ? "Заполнена" : "В процессе";
  if (key === "customerFullName") return [row.firstName, row.lastName].filter(Boolean).join(" ") || row.phone;
  if (key === "subscriptionStatus") return objectAt(row, "household.subscriptions.0.status");
  if (key === "allergySummary") {
    const members = (objectAt(row, "household.members") ?? []) as Array<Record<string, unknown>>;
    return [...new Set(members.map((member) => String(staffValue(member, "allergyNames", locale))))].join("; ") || undefined;
  }
  if (key === "allergyNames") {
    const allergies = row.allergies as Array<{ allergen?: { nameRu?: string }; freeText?: string; requiresReview?: boolean }> | undefined;
    return allergies?.length ? allergies.map((item) => `${item.allergen?.nameRu ?? item.freeText ?? "Ограничение"}${item.requiresReview ? " · на проверке" : ""}`).join(", ") : objectAt(row, "profile.allergyDeclarationStatus") === "NONE" ? "Нет известных аллергий" : "Не указано";
  }
  if (key === "foodPreferenceNames") return (row.foodPreferences as Array<{ ingredient?: { nameRu?: string }; kind: string }> | undefined)?.map((item) => `${item.kind === "PREFERRED" ? "Любит" : "Не любит"}: ${item.ingredient?.nameRu ?? "Продукт"}`).join("; ") || "Не указано";
  if (key === "availableQuantity") return Math.max(0, Number(row.onHandQuantity ?? 0) - Number(row.reservedQuantity ?? 0));
  if (key === "supplier.name" && row.ingredient) return objectAt(row, "ingredient.purchaseItems.0.purchase.supplier.name");
  if (key === "addressSnapshot.address") {
    const address = row.addressSnapshot as Record<string, unknown> | undefined;
    return [address?.streetAddress, address?.apartment ? `кв. ${address.apartment}` : undefined].filter(Boolean).join(", ") || address?.label;
  }
  if (key === "slotSnapshot.label") {
    const slot = row.slotSnapshot as Record<string, unknown> | undefined;
    if (slot?.startMinutes !== undefined && slot?.endMinutes !== undefined) {
      return slotWindowLabel(Number(slot.startMinutes), Number(slot.endMinutes));
    }
    return slot?.label ?? slot?.code;
  }
  if (key === "ownerName") {
    const owner = row.owner as Record<string, unknown> | undefined;
    return [owner?.firstName, owner?.lastName].filter(Boolean).join(" ") || owner?.phone;
  }
  if (key === "customerName") {
    const owner = objectAt(row, "purchase.household.owner") as Record<string, unknown> | undefined;
    return [owner?.firstName, owner?.lastName].filter(Boolean).join(" ") || owner?.phone;
  }
  if (key === "paymentMethodName") {
    const method = row.paymentMethod as Record<string, unknown> | undefined;
    if (method?.last4) return `${method.brand ?? "Карта"} •••• ${method.last4}`;
    return row.provider;
  }
  if (key === "amountKzt" && row.purchase) {
    const purchase = row.purchase as Record<string, unknown>;
    return Number(purchase.cashKzt ?? 0) + Number(purchase.bonusKzt ?? 0);
  }
  if (key === "receiptStatus") {
    const receipts = objectAt(row, "purchase.receipts") as Array<{ fiscal: boolean; status: string }> | undefined;
    return receipts?.[0]?.fiscal ? "чек" : "—";
  }
  if (key === "refundTotal") return Number(row.cashKzt ?? 0) + Number(row.bonusKzt ?? 0);
  if (key === "employeeName") {
    const user = row.user as Record<string, unknown> | undefined;
    return [user?.firstName, user?.lastName].filter(Boolean).join(" ") || row.phone;
  }
  if (key === "passwordState") return row.credential ? "Задан" : "Не задан";
  if (key === "roleNames") return (row.roles as Array<{ role?: { code?: string; name?: string } }> | undefined)?.map((entry) => roleName(entry.role, locale)).filter(Boolean).join(", ");
  if (key === "mealName") {
    const translations = (row.translations ?? objectAt(row, "meal.translations")) as Array<{ locale: string; name: string }> | undefined;
    return translations?.find((entry) => entry.locale === locale)?.name ?? translations?.find((entry) => entry.locale === "ru")?.name ?? translations?.[0]?.name ?? row.nameRu ?? row.code ?? objectAt(row, "meal.code");
  }
  if (key === "allergens") {
    const components = (row.ingredients as Array<{ ingredient?: { allergens?: Array<{ allergen?: { nameRu?: string } }> } }> | undefined) ?? [];
    const names = new Set(components.flatMap((component) => component.ingredient?.allergens?.map((item) => item.allergen?.nameRu).filter((name): name is string => Boolean(name)) ?? []));
    return names.size ? [...names].join(", ") : "нет";
  }
  if (key === "discount") return row.mechanic === "PERCENT_DISCOUNT" ? `${Number(row.value ?? 0) / 100}%` : row.mechanic === "BONUS_GRANT" ? `${Number(row.value ?? 0).toLocaleString("ru-RU")} бонусов` : `${Number(row.value ?? 0).toLocaleString("ru-RU")} ₸`;
  if (key === "forecast") return undefined;
  return objectAt(row, key);
}

export function staffFormat(value: unknown, column: StaffColumn, locale = "ru"): string {
  if (column.key === "mealType") return ({ ru: { BREAKFAST: "Завтрак", LUNCH: "Обед", DINNER: "Ужин" }, kk: { BREAKFAST: "Таңғы ас", LUNCH: "Түскі ас", DINNER: "Кешкі ас" }, en: { BREAKFAST: "Breakfast", LUNCH: "Lunch", DINNER: "Dinner" } } as Record<string,Record<string,string>>)[locale]?.[String(value)] ?? String(value ?? "—");
  if (column.key === "compositionVerified" && typeof value === "boolean") return value ? ({ru:"Да",kk:"Иә",en:"Yes"}[locale] ?? "Yes") : ({ru:"Нет",kk:"Жоқ",en:"No"}[locale] ?? "No");
  if (value === null || value === undefined || value === "") return "—";
  if (column.key === "type") return ({ ALLERGY_REVIEW_REQUIRED: "Уточнить аллергию", ALLERGY_PROFILE_CHANGED: "Изменены ограничения", RECOMMENDATION_RECOMPUTE_FAILED: "Проверить подбор рациона" } as Record<string,string>)[String(value)] ?? String(value);
  if (column.key === "profile.goal") return ({ MAINTAIN: "Поддержание веса", LOSE_WEIGHT: "Снижение веса", GAIN_WEIGHT: "Набор веса", SPORT: "Спортивная цель" } as Record<string,string>)[String(value)] ?? String(value);
  if (column.key === "onboardingStep") return ({ FAMILY: "Состав семьи", MEMBERS: "Анкеты", ADDRESS: "Доставка", RECOMMENDATIONS: "Рацион", COMPLETED: "Готово" } as Record<string,string>)[String(value)] ?? String(value);
  if (column.key === "reportType") return reportRu[String(value)] ?? String(value);
  if (column.key === "reason" && typeof value === "string") return reasonRu[value] ?? value;
  if (column.key === "bonusMultiplierBps") return `${Number(value) / 100}%`;
  if (column.key === "rating") return `${"★".repeat(Math.max(0, Math.min(5, Number(value))))}${"☆".repeat(Math.max(0, 5 - Math.min(5, Number(value))))}`;
  if (column.kind === "status") return statusRu[String(value).toUpperCase()] ?? String(value);
  if (column.kind === "money") return `${Number(value).toLocaleString("ru-RU")} ₸`;
  if (column.kind === "number") return Number(value).toLocaleString("ru-RU", { maximumFractionDigits: 2 });
  if (column.kind === "date") {
    const date = new Date(String(value));
    return Number.isNaN(date.getTime()) ? String(value) : new Intl.DateTimeFormat("ru-RU", ["serviceDate", "birthDate", "currentEndDate"].includes(column.key) ? { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" } : { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit", timeZone: "Asia/Almaty" }).format(date);
  }
  if (typeof value === "boolean") return value ? "Да" : "Нет";
  if (typeof value === "object") return "—";
  return String(value);
}

export function staffTitle(sectionId: string, row: Record<string, unknown>, locale = "ru"): string {
  if (sectionId === "meals") return String(staffValue(row, "mealName", locale) ?? "—");
  const keys = sectionId === "customers" ? ["customerFullName"] : sectionId === "subscriptions" ? ["household.owner.firstName", "household.owner.phone"] : sectionId === "tasks" ? ["member.firstName"] : sectionId === "inventory" ? ["ingredient.nameRu", "nameRu"] : sectionId === "support" ? ["subject", "ownerName"] : sectionId === "reviews" ? ["mealName"] : sectionId === "purchases" ? ["number"] : sectionId === "employees" ? ["employeeName"] : sectionId === "payments" ? ["customerName"] : sectionId === "refunds" ? ["customerName"] : ["nameRu", "name", "firstName", "code", "phone", "eventCode", "serviceDate"];
  if (sectionId === "exports") return staffFormat(row.reportType, { key: "reportType", label: "" });
  if (sectionId === "menus") return staffFormat(row.serviceDate, { key: "serviceDate", label: "", kind: "date" });
  return keys.map((key) => staffValue(row, key)).find((value) => typeof value === "string" && value.length > 0) as string ?? "Детали";
}

export function staffRowStatus(row: Record<string, unknown>): unknown {
  if (row.status !== undefined) return row.status;
  if (row.active !== undefined) return row.active;
  if (row.onHandQuantity !== undefined) {
    const available = Number(staffValue(row, "availableQuantity"));
    const minimum = Number(objectAt(row, "ingredient.minimumLevel") ?? 0);
    const critical = Number(objectAt(row, "ingredient.criticalLevel") ?? 0);
    if (critical > 0 && available < critical) return "LOW_STOCK";
    if (available < minimum) return "WARNING_STOCK";
  }
  return undefined;
}

/** Slot minutes are relative to the service date; negative = the evening before. */
export function slotWindowLabel(startMinutes: number, endMinutes: number) {
  const clock = (minutes: number) => {
    const local = ((minutes % 1440) + 1440) % 1440;
    return `${String(Math.floor(local / 60)).padStart(2, "0")}:${String(local % 60).padStart(2, "0")}`;
  };
  const range = `${clock(startMinutes)}–${clock(endMinutes)}`;
  return startMinutes < 0 ? `накануне ${range}` : range;
}
