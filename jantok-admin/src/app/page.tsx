"use client";

import { FormEvent, useCallback, useEffect, useMemo, useRef, useState } from "react";
import Image from "next/image";
import styles from "./page.module.css";
import { slotWindowLabel, staffColumns, staffFormat, staffRowStatus, staffTitle, staffValue, type StaffColumn } from "./staff-view";

const api =
  process.env.NEXT_PUBLIC_API_BASE_URL ?? "http://localhost:8080/api/v1";
type Employee = {
  phone: string;
  user?: { firstName?: string; lastName?: string };
  roles: Array<{
    role: {
      name: string;
      permissions: Array<{ permission: { code: string } }>;
    };
  }>;
};
type Section = {
  id: string;
  label: string;
  group: string;
  permission: string;
  endpoint?: string;
};

/** Warehouse and purchasing are frozen until the kitchen keeps stock in the system. */
const warehouseEnabled = process.env.NEXT_PUBLIC_WAREHOUSE_ENABLED === "true";
const warehouseSectionIds = new Set(["inventory", "suppliers", "purchases", "waste"]);

const allSections: Section[] = [
  {
    id: "dashboard",
    label: "Dashboard",
    group: "Обзор",
    permission: "analytics.view",
    endpoint: "/staff/dashboard",
  },
  { id: "tasks", label: "Checks", group: "Поддержка", permission: "support.manage" },
  ...[
    ["customers", "Customers"],
    ["households", "Households"],
    ["members", "Members"],
  ].map(([id, label]) => ({
    id,
    label,
    group: "Клиенты",
    permission: "users.view",
  })),
  {
    id: "subscriptions",
    label: "Subscriptions",
    group: "Подписки и заказы",
    permission: "subscriptions.edit",
  },
  {
    id: "orders",
    label: "Orders and calendar",
    group: "Подписки и заказы",
    permission: "orders.edit",
  },
  ...[
    ["menus", "Menu"],
    ["meals", "Meals"],
    ["ingredients", "Ingredients"],
    ["allergens", "Allergens"],
    ["nutrition", "Nutrition Rules"],
  ].map(([id, label]) => ({
    id,
    label,
    group: "Питание",
    permission: "menu.edit",
  })),
  ...[
    ["kitchen", "Kitchen"],
    ["production", "Production"],
    ["packing", "Packing"],
    ["labels", "Labels"],
  ].map(([id, label]) => ({
    id,
    label,
    group: "Кухня",
    permission: "kitchen.manage",
  })),
  ...[
    ["inventory", "Inventory"],
    ["suppliers", "Suppliers"],
    ["purchases", "Purchases"],
    ["waste", "Waste"],
  ].map(([id, label]) => ({
    id,
    label,
    group: "Склад",
    permission: "inventory.manage",
  })),
  {
    id: "deliveries",
    label: "Deliveries",
    group: "Доставка",
    permission: "delivery.manage",
  },
  {
    id: "payments",
    label: "Payments",
    group: "Деньги",
    permission: "refund.manage",
  },
  {
    id: "refunds",
    label: "Refunds",
    group: "Деньги",
    permission: "refund.manage",
  },
  {
    id: "receipts",
    label: "Receipts",
    group: "Деньги",
    permission: "fiscalization.manage",
  },
  {
    id: "addons",
    label: "Add-ons",
    group: "Дополнения",
    permission: "menu.edit",
  },
  {
    id: "promocodes",
    label: "Promocodes",
    group: "Лояльность",
    permission: "promocodes.manage",
  },
  {
    id: "club",
    label: "JANTOK CLUB",
    group: "Лояльность",
    permission: "loyalty.manage",
  },
  {
    id: "bonuses",
    label: "Bonuses",
    group: "Лояльность",
    permission: "bonuses.adjust",
  },
  {
    id: "referrals",
    label: "Referrals",
    group: "Лояльность",
    permission: "loyalty.manage",
  },
  {
    id: "reviews",
    label: "Reviews",
    group: "Обратная связь",
    permission: "reviews.manage",
  },
  {
    id: "support",
    label: "Support",
    group: "Обратная связь",
    permission: "support.manage",
  },
  {
    id: "notifications",
    label: "Notifications",
    group: "Коммуникации",
    permission: "notifications.manage",
  },
  {
    id: "notificationLog",
    label: "Sent log",
    group: "Коммуникации",
    permission: "notifications.manage",
  },
  {
    id: "analytics",
    label: "Analytics",
    group: "Отчётность",
    permission: "analytics.view",
    endpoint: "/staff/analytics/summary",
  },
  {
    id: "exports",
    label: "Exports",
    group: "Отчётность",
    permission: "exports.create",
    endpoint: "/staff/analytics/exports",
  },
  {
    id: "employees",
    label: "Employees",
    group: "Управление",
    permission: "employees.manage",
  },
  {
    id: "roles",
    label: "Roles",
    group: "Управление",
    permission: "roles.manage",
  },
  {
    id: "permissions",
    label: "Permissions",
    group: "Управление",
    permission: "roles.manage",
  },
  {
    id: "audit",
    label: "Audit Logs",
    group: "Управление",
    permission: "audit.view",
  },
  {
    id: "settings",
    label: "System Settings",
    group: "Управление",
    permission: "settings.manage",
    endpoint: "/staff/settings",
  },
];
const sections = allSections.filter((section) => warehouseEnabled || !warehouseSectionIds.has(section.id));

function short(value: unknown) {
  if (value === null || value === undefined) return "—";
  const text =
    typeof value === "object" ? JSON.stringify(value) : String(value);
  return text.length > 90 ? `${text.slice(0, 87)}…` : text;
}

type UiLocale = "kk" | "ru" | "en";
const copy = {
  kk: {
    admin: "Операциялық панель",
    phone: "Телефон",
    getOtp: "OTP алу",
    code: "Код",
    password: "Қызметкер құпиясөзі",
    enrollPassword: "Құпиясөзді алғаш рет орнату",
    enrollmentDone: "Құпиясөз орнатылды. Кодты қайта сұрап, құпиясөзбен кіріңіз.",
    firstName: "Аты",
    lastName: "Тегі",
    login: "Кіру",
    logout: "Шығу",
    loggingOut: "Шығу орындалуда…",
    logoutOffline: "Бұл құрылғыдан шықтыңыз. Сервер сессияны аяқтағанын растамады. Байланысты тексеріңіз.",
    refresh: "Жаңарту",
    realData: "● НАҚТЫ ДЕРЕКТЕР",
    newSetting: "Жаңа баптау нұсқасы",
    secretWarning: "Провайдер құпиялары мен кілттерін сервер қабылдамайды.",
    group: "Топ",
    key: "Кілт",
    status: "Мәртебе",
    reason: "Себеп",
    save: "Тексеру және сақтау",
    protectedExport: "Қорғалған экспорт",
    exportHint:
      "Сүзгілер, бірліктер, валюта және уақыт job пен файлда сақталады.",
    report: "Есеп",
    format: "Формат",
    create: "Қалыптастыру",
    search: "Ағымдағы тізімнен іздеу",
    rows: "жол",
    page: "бет",
    loading: "Сақталған деректер жүктелуде…",
    noData: "Ағымдағы сүзгілер бойынша дерек жоқ.",
    action: "Әрекет",
    block: "Бұғаттау",
    hide: "Жасыру",
    reply: "Жауап беру",
    details: "Толығырақ",
    back: "Артқа",
    next: "Келесі",
  },
  ru: {
    admin: "Операционная панель",
    phone: "Телефон",
    getOtp: "Получить OTP",
    code: "Код",
    password: "Пароль сотрудника",
    enrollPassword: "Первичная установка пароля",
    enrollmentDone: "Пароль задан. Запросите новый код и войдите с паролем.",
    firstName: "Имя",
    lastName: "Фамилия",
    login: "Войти",
    logout: "Выйти",
    loggingOut: "Выходим…",
    logoutOffline: "Вы вышли на этом устройстве. Сервер не подтвердил завершение сессии. Проверьте соединение.",
    refresh: "Обновить",
    realData: "● РЕАЛЬНЫЕ ДАННЫЕ",
    newSetting: "Новая версия настройки",
    secretWarning: "Секреты и ключи провайдеров сервер отклоняет.",
    group: "Группа",
    key: "Ключ",
    status: "Статус",
    reason: "Причина",
    save: "Проверить и сохранить",
    protectedExport: "Защищённый экспорт",
    exportHint: "Фильтры, единицы, валюта и время сохраняются в job и файле.",
    report: "Отчёт",
    format: "Формат",
    create: "Сформировать",
    search: "Поиск в текущей выборке",
    rows: "строк",
    page: "стр.",
    loading: "Загрузка сохранённых данных…",
    noData: "По текущим фильтрам данных нет.",
    action: "Действие",
    block: "Блокировать",
    hide: "Скрыть",
    reply: "Ответить",
    details: "Детали",
    back: "Назад",
    next: "Далее",
  },
  en: {
    admin: "Operations panel",
    phone: "Phone",
    getOtp: "Get OTP",
    code: "Code",
    password: "Staff password",
    enrollPassword: "Set password for the first time",
    enrollmentDone: "Password set. Request a new code and sign in with it.",
    firstName: "First name",
    lastName: "Last name",
    login: "Sign in",
    logout: "Sign out",
    loggingOut: "Signing out…",
    logoutOffline: "Signed out on this device. The server did not confirm session revocation. Check your connection.",
    refresh: "Refresh",
    realData: "● REAL DATA",
    newSetting: "New settings version",
    secretWarning: "The server rejects provider secrets and private keys.",
    group: "Group",
    key: "Key",
    status: "Status",
    reason: "Reason",
    save: "Validate and save",
    protectedExport: "Protected export",
    exportHint:
      "Filters, units, currency and generation time are stored in the job and file.",
    report: "Report",
    format: "Format",
    create: "Generate",
    search: "Search current result",
    rows: "rows",
    page: "page",
    loading: "Loading persisted data…",
    noData: "No data matches the current filters.",
    action: "Action",
    block: "Block",
    hide: "Hide",
    reply: "Reply",
    details: "Details",
    back: "Back",
    next: "Next",
  },
} as const;

const sectionCopy: Record<string, Record<UiLocale, string>> = {
  tasks: { kk: "Тексерулер", ru: "Проверки ограничений", en: "Restriction checks" },
  dashboard: { kk: "Бақылау тақтасы", ru: "Панель", en: "Dashboard" },
  customers: { kk: "Клиенттер", ru: "Клиенты", en: "Customers" },
  households: { kk: "Отбасылар", ru: "Домохозяйства", en: "Households" },
  members: { kk: "Қатысушылар", ru: "Участники", en: "Members" },
  subscriptions: { kk: "Жазылымдар", ru: "Подписки", en: "Subscriptions" },
  orders: {
    kk: "Тапсырыстар және күнтізбе",
    ru: "Заказы и календарь",
    en: "Orders and calendar",
  },
  menus: { kk: "Мәзір", ru: "Меню", en: "Menu" },
  meals: { kk: "Тағамдар", ru: "Блюда", en: "Meals" },
  ingredients: { kk: "Ингредиенттер", ru: "Ингредиенты", en: "Ingredients" },
  allergens: { kk: "Аллергендер", ru: "Аллергены", en: "Allergens" },
  nutrition: {
    kk: "Тамақтану ережелері",
    ru: "Правила питания",
    en: "Nutrition rules",
  },
  kitchen: { kk: "Ас үй", ru: "Кухня", en: "Kitchen" },
  production: { kk: "Өндіріс", ru: "Производство", en: "Production" },
  packing: { kk: "Жинақтау", ru: "Комплектация", en: "Packing" },
  labels: { kk: "Жапсырмалар", ru: "Этикетки", en: "Labels" },
  inventory: { kk: "Қалдықтар", ru: "Остатки", en: "Stock" },
  suppliers: { kk: "Жеткізушілер", ru: "Поставщики", en: "Suppliers" },
  purchases: { kk: "Қабылдау және сатып алу", ru: "Приёмка и закупки", en: "Receiving and purchases" },
  waste: { kk: "Қалдықтар", ru: "Списания", en: "Waste" },
  deliveries: { kk: "Күндік жоспар", ru: "План на день", en: "Daily plan" },
  payments: { kk: "Төлемдер", ru: "Оплаты", en: "Payments" },
  refunds: { kk: "Қайтарымдар", ru: "Возвраты", en: "Refunds" },
  receipts: { kk: "Түбіртектер", ru: "Чеки", en: "Receipts" },
  addons: { kk: "Қосымшалар", ru: "Дополнения", en: "Add-ons" },
  promocodes: { kk: "Промокодтар", ru: "Промокоды", en: "Promocodes" },
  club: { kk: "Бонустық бағдарламалар", ru: "Бонусные программы", en: "Bonus programs" },
  bonuses: { kk: "Бонустар", ru: "Бонусы", en: "Bonuses" },
  referrals: { kk: "Рефералдар", ru: "Рефералы", en: "Referrals" },
  reviews: { kk: "Пікірлерді тексеру", ru: "Модерация отзывов", en: "Review moderation" },
  support: { kk: "Өтініштер", ru: "Обращения", en: "Support tickets" },
  notifications: { kk: "Мәтіндер", ru: "Тексты", en: "Templates" },
  notificationLog: { kk: "Жіберілгендер журналы", ru: "Журнал отправленных", en: "Sent log" },
  analytics: { kk: "Аналитика", ru: "Аналитика", en: "Analytics" },
  exports: { kk: "Экспорт", ru: "Экспорт", en: "Exports" },
  employees: { kk: "Қызметкерлер", ru: "Сотрудники", en: "Employees" },
  roles: { kk: "Рөлдер", ru: "Роли", en: "Roles" },
  permissions: { kk: "Рұқсаттар", ru: "Права", en: "Permissions" },
  audit: { kk: "Әрекеттер журналы", ru: "Журнал действий", en: "Action log" },
  settings: {
    kk: "Жүйе баптаулары",
    ru: "Бизнес-условия",
    en: "System settings",
  },
};

const sectionLabel = (section: Section, locale: UiLocale) =>
  sectionCopy[section.id]?.[locale] ?? section.label;

const allStaffNavigation: Array<{
  id: string;
  sections: string[];
  label: Record<UiLocale, string>;
  icon: string;
}> = [
  { id: "overview", sections: ["dashboard"], label: { ru: "Обзор", kk: "Шолу", en: "Overview" }, icon: "M3 11l9-7 9 7v9H3z M9 20v-6h6v6" },
  { id: "orders", sections: ["orders"], label: { ru: "Заказы", kk: "Тапсырыстар", en: "Orders" }, icon: "M5 6h14 M5 12h14 M5 18h14" },
  { id: "customers", sections: ["customers", "households", "members", "subscriptions"], label: { ru: "Клиенты и подписки", kk: "Клиенттер және жазылымдар", en: "Customers and plans" }, icon: "M16 20v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M9 10a4 4 0 1 0 0-8 4 4 0 0 0 0 8 M18 11a3 3 0 0 1 3 3v6" },
  { id: "menu", sections: ["menus", "meals", "ingredients", "allergens", "nutrition"], label: { ru: "Меню и рационы", kk: "Мәзір мен рациондар", en: "Menu and meals" }, icon: "M5 3h14v18H5z M8 8h8 M8 12h8 M8 16h5" },
  { id: "kitchen", sections: ["kitchen", "production", "packing", "labels"], label: { ru: "Кухня и план", kk: "Ас үй және жоспар", en: "Kitchen and plan" }, icon: "M4 11h16l-2 9H6z M7 11V5 M12 11V3 M17 11V5" },
  { id: "warehouse", sections: ["inventory", "purchases", "suppliers", "waste"], label: { ru: "Склад и закупки", kk: "Қойма және сатып алу", en: "Warehouse and purchasing" }, icon: "M3 7l9-4 9 4v10l-9 4-9-4z M3 7l9 4 9-4 M12 11v10" },
  { id: "delivery", sections: ["deliveries"], label: { ru: "Доставки", kk: "Жеткізу", en: "Deliveries" }, icon: "M2 7h12v10H2z M14 10h4l4 4v3h-8 M5 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4 M18 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4" },
  { id: "feedback", sections: ["support", "tasks", "reviews"], label: { ru: "Поддержка и отзывы", kk: "Қолдау және пікірлер", en: "Support and reviews" }, icon: "M4 5h16v12H9l-5 4z" },
  { id: "addons", sections: ["addons"], label: { ru: "Дополнения", kk: "Қосымшалар", en: "Add-ons" }, icon: "M4 4h16v16H4z M12 8v8 M8 12h8" },
  { id: "notifications", sections: ["notifications", "notificationLog"], label: { ru: "Уведомления", kk: "Хабарландырулар", en: "Notifications" }, icon: "M5 18h14l-2-3V9a5 5 0 0 0-10 0v6z M10 21h4" },
  { id: "payments", sections: ["payments", "refunds", "receipts"], label: { ru: "Платежи и возвраты", kk: "Төлемдер және қайтарымдар", en: "Payments and refunds" }, icon: "M3 6h18v12H3z M3 10h18 M7 15h4" },
  { id: "loyalty", sections: ["promocodes", "club", "bonuses", "referrals"], label: { ru: "Промокоды и CLUB", kk: "Промокодтар және CLUB", en: "Promocodes and CLUB" }, icon: "M3 8l18-5-5 18-4-7-7-3z" },
  { id: "analytics", sections: ["analytics", "exports"], label: { ru: "Аналитика", kk: "Аналитика", en: "Analytics" }, icon: "M4 20V9 M10 20V4 M16 20v-8 M22 20V7" },
  { id: "access", sections: ["employees", "roles", "permissions", "audit", "settings"], label: { ru: "Сотрудники и права", kk: "Қызметкерлер және құқықтар", en: "Staff and access" }, icon: "M12 3l8 3v6c0 5-3 8-8 10-5-2-8-5-8-10V6z M9 12l2 2 4-4" },
];
const staffNavigation = allStaffNavigation.filter((item) => warehouseEnabled || item.id !== "warehouse");

function StaffNavIcon({ path }: { path: string }) {
  return <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={path} /></svg>;
}

function StatusBadge({ value, locale }: { value: unknown; locale: UiLocale }) {
  const status = short(value).toUpperCase();
  const translated: Record<string, Record<UiLocale, string>> = {
    ACTIVE: { ru: "Активен", kk: "Белсенді", en: "Active" },
    APPROVED: { ru: "Действует", kk: "Қолданыста", en: "Approved" },
    RETIRED: { ru: "Завершён", kk: "Аяқталған", en: "Retired" },
    HIDDEN: { ru: "Скрыт", kk: "Жасырылған", en: "Hidden" },
    PENDING: { ru: "Ожидание", kk: "Күтуде", en: "Pending" },
    ORDERED: { ru: "Заказана", kk: "Тапсырыс берілді", en: "Ordered" },
    PARTIALLY_RECEIVED: { ru: "Принята частично", kk: "Ішінара қабылданды", en: "Partially received" },
    RECEIVED: { ru: "Принята", kk: "Қабылданды", en: "Received" },
    TRUE: { ru: "Опубликован", kk: "Жарияланған", en: "Published" },
    FALSE: { ru: "Черновик", kk: "Жоба", en: "Draft" },
    PLANNED: { ru: "Запланирован", kk: "Жоспарланған", en: "Planned" },
    READY: { ru: "Готово", kk: "Дайын", en: "Ready" },
    COMPLETED: { ru: "Завершён", kk: "Аяқталды", en: "Completed" },
    PAID: { ru: "Оплачено", kk: "Төленді", en: "Paid" },
    CAPTURED: { ru: "Оплачено", kk: "Төленді", en: "Paid" },
    AUTHORIZED: { ru: "Ожидаем подтверждение", kk: "Растауды күтеміз", en: "Awaiting confirmation" },
    DECLINED: { ru: "Отклонено", kk: "Қабылданбады", en: "Declined" },
    REQUESTED: { ru: "На рассмотрении", kk: "Қаралуда", en: "Under review" },
    SUCCEEDED: { ru: "Возврат выполнен", kk: "Қайтарым орындалды", en: "Refund complete" },
    LOW_STOCK: { ru: "Ниже порога", kk: "Шектен төмен", en: "Low stock" },
    PUBLISHED: { ru: "Опубликован", kk: "Жарияланған", en: "Published" },
    DRAFT: { ru: "Черновик", kk: "Жоба", en: "Draft" },
    OPEN: { ru: "Новое", kk: "Жаңа", en: "New" },
    WAITING_FOR_SUPPORT: { ru: "В работе", kk: "Жұмыста", en: "In progress" },
    WAITING_FOR_CUSTOMER: { ru: "Ждёт клиента", kk: "Клиентті күтуде", en: "Waiting for customer" },
    SCHEDULED: { ru: "Запланирован", kk: "Жоспарланған", en: "Scheduled" },
    IN_PRODUCTION: { ru: "Готовится", kk: "Дайындалуда", en: "Preparing" },
    PACKING: { ru: "Упаковывается", kk: "Қапталуда", en: "Packing" },
    DELIVERY_CREATED: { ru: "Курьер вызван", kk: "Курьер шақырылды", en: "Courier called" },
    COURIER_ASSIGNED: { ru: "Курьер назначен", kk: "Курьер тағайындалды", en: "Courier assigned" },
    ON_THE_WAY: { ru: "В пути", kk: "Жолда", en: "On the way" },
    NO_ANSWER: { ru: "Не связались", kk: "Байланыс жоқ", en: "No answer" },
    DELIVERY_FAILED: { ru: "Не состоялась", kk: "Жеткізілмеді", en: "Delivery failed" },
    FAILED: { ru: "Ошибка", kk: "Қате", en: "Failed" },
    CANCELLED: { ru: "Отменён", kk: "Бас тартылды", en: "Cancelled" },
  };
  const label = translated[status]?.[locale] ?? short(value);
  const tone = status === "UNKNOWN" ? "unknown" : /FAIL|ERROR|BLOCK|CANCEL|REJECT|LOW|SHORT|FAILED|ОШИБ|ОТМЕН/.test(status)
    ? "alert"
    : /DONE|READY|PAID|ACTIVE|SUCCESS|SUCCEEDED|CAPTURED|DELIVERED|COMPLETED|ГОТОВ|АКТИВ/.test(status)
      ? "success"
      : "neutral";
  return <span className={`${styles.statusBadge} ${styles[tone]}`}>{label}</span>;
}

const columnCopy: Record<string, Record<UiLocale, string>> = {
  photoUrl: { kk: "Фото", ru: "Фото", en: "Photo" },
  mealName: { kk: "Тағам", ru: "Блюдо", en: "Dish" },
  mealType: { kk: "Ас уақыты", ru: "Приём пищи", en: "Meal" },
  active: { kk: "Мәзірде", ru: "В меню", en: "Published" },
  compositionVerified: { kk: "Құрамы тексерілген", ru: "Состав проверен", en: "Ingredients verified" },
  caloriesKcal: { kk: "ккал", ru: "ккал", en: "kcal" },
  nutritionSummary: { kk: "А / М / К, г", ru: "Б / Ж / У, г", en: "P / F / C, g" },
  nameRu: { kk: "Атауы", ru: "Наименование", en: "Name" },
  name: { kk: "Атауы", ru: "Наименование", en: "Name" },
  unit: { kk: "Бірл.", ru: "Ед.", en: "Unit" },
  storage: { kk: "Сақтау", ru: "Хранение", en: "Storage" },
  supplier: { kk: "Жеткізуші", ru: "Поставщик", en: "Supplier" },
  physicalQuantity: { kk: "Нақты", ru: "Факт", en: "On hand" },
  availableQuantity: { kk: "Қолжетімді", ru: "Доступно", en: "Available" },
  phone: { kk: "Телефон", ru: "Телефон", en: "Phone" },
  firstName: { kk: "Аты", ru: "Имя", en: "First name" },
  lastName: { kk: "Тегі", ru: "Фамилия", en: "Last name" },
  status: { kk: "Күйі", ru: "Статус", en: "Status" },
  locale: { kk: "Тілі", ru: "Язык", en: "Language" },
  createdAt: { kk: "Құрылды", ru: "Создано", en: "Created" },
  updatedAt: { kk: "Жаңартылды", ru: "Обновлено", en: "Updated" },
  serviceDate: { kk: "Қызмет күні", ru: "Дата услуги", en: "Service date" },
  amountKzt: { kk: "Сома, ₸", ru: "Сумма, ₸", en: "Amount, ₸" },
  totalKzt: { kk: "Барлығы, ₸", ru: "Итого, ₸", en: "Total, ₸" },
  reason: { kk: "Себебі", ru: "Причина", en: "Reason" },
  generatedAt: { kk: "Жаңартылған", ru: "Обновлено", en: "Updated" },
  source: { kk: "Дерек көзі", ru: "Источник", en: "Source" },
  customers: { kk: "Клиенттер", ru: "Клиенты", en: "Customers" },
  activeSubscriptions: {
    kk: "Белсенді жазылымдар",
    ru: "Активные подписки",
    en: "Active subscriptions",
  },
  todayOrders: {
    kk: "Бүгінгі тапсырыстар",
    ru: "Заказы сегодня",
    en: "Today's orders",
  },
  openSupport: {
    kk: "Ашық өтініштер",
    ru: "Открытые обращения",
    en: "Open support",
  },
  paymentFailures: {
    kk: "Төлем қателері",
    ru: "Ошибки оплаты",
    en: "Payment failures",
  },
  lowStock: {
    kk: "Аз қалдық",
    ru: "Низкие остатки",
    en: "Low stock",
  },
};

const columnLabel = (column: string, locale: UiLocale) =>
  columnCopy[column]?.[locale] ??
  column
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .replace(/^./, (value) => value.toUpperCase());

const summaryValue = (key: string, value: unknown, locale: UiLocale) => {
  if (key === "source")
    return {
      kk: "Сақталған операциялық деректер",
      ru: "Сохранённые операционные данные",
      en: "Persisted operational data",
    }[locale];
  if (key === "generatedAt" && typeof value === "string")
    return new Intl.DateTimeFormat(locale, {
      dateStyle: "medium",
      timeStyle: "short",
      timeZone: "Asia/Almaty",
    }).format(new Date(value));
  return short(value);
};

const kitchenCopy = {
  kk: {
    eyebrow: "БҮГІНГІ АУЫСЫМ",
    title: "Ас үйдің жұмыс орталығы",
    body: "Өндіріс, жинақтау және жапсырмаларды бір жерден бақылаңыз.",
    live: "Ауысым белсенді",
    all: "Барлық тапсырма",
    ready: "Дайын",
    progress: "Орындалуда",
    attention: "Назар аудару",
    flow: "Жұмыс кезеңдері",
    queue: "Ағымдағы кезек",
    empty: "Бұл кезеңде белсенді тапсырмалар жоқ.",
    details: "Тапсырманы ашу",
    tasks: "тапсырма",
  },
  ru: {
    eyebrow: "СМЕНА СЕГОДНЯ",
    title: "Рабочий центр кухни",
    body: "Производство, комплектация и этикетки в одном понятном потоке.",
    live: "Смена активна",
    all: "Все задачи",
    ready: "Готово",
    progress: "В работе",
    attention: "Требует внимания",
    flow: "Этапы работы",
    queue: "Текущая очередь",
    empty: "На этом этапе нет активных задач.",
    details: "Открыть задачу",
    tasks: "задач",
  },
  en: {
    eyebrow: "TODAY'S SHIFT",
    title: "Kitchen workspace",
    body: "Production, packing, and labels in one clear operational flow.",
    live: "Shift active",
    all: "All tasks",
    ready: "Ready",
    progress: "In progress",
    attention: "Needs attention",
    flow: "Workflow",
    queue: "Current queue",
    empty: "There are no active tasks at this stage.",
    details: "Open task",
    tasks: "tasks",
  },
} as const;

const kitchenSections = ["kitchen", "production", "packing", "labels"];

function AnalyticsBoard({ summary }: { summary: Record<string, unknown> }) {
  const periodDay = (value: unknown) => {
    const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(value));
    return match ? `${match[3]}.${match[2]}.${match[1]}` : "—";
  };
  const get = (key: string): Record<string, unknown> => {
    const value = summary[key];
    return value && typeof value === "object" && !Array.isArray(value) ? value as Record<string, unknown> : {};
  };
  const finance = get("finance");
  const customers = get("customers");
  const subscriptions = get("subscriptions");
  const kitchen = get("kitchen");
  const inventory = get("inventory");
  const delivery = get("delivery");
  const support = get("support");
  const deliveryEntries = Object.entries(delivery).filter(([, value]) => typeof value === "number") as Array<[string, number]>;
  const deliveryTotal = deliveryEntries.reduce((sum, [, value]) => sum + value, 0);
  const revenueSeries = (Array.isArray(summary.revenueByDay) ? summary.revenueByDay : []) as Array<{ day: string; revenueKzt: number }>;
  const deliverySlots = (Array.isArray(summary.deliveryBySlot) ? summary.deliveryBySlot : []) as Array<{ startMinutes: number | null; endMinutes: number | null; count: number }>;
  const revenueMax = Math.max(1, ...revenueSeries.map((entry) => Number(entry.revenueKzt)));
  const chartPoints = revenueSeries.map((entry, index) => `${22 + index / Math.max(1, revenueSeries.length - 1) * 376},${160 - Number(entry.revenueKzt) / revenueMax * 130}`).join(" ");
  const subscriptionEntries = Object.entries(subscriptions).filter(([, value]) => typeof value === "number") as Array<[string, number]>;
  const reasons = new Map<string, number>();
  if (Array.isArray(support.breakdown)) support.breakdown.forEach((entry) => {
    if (entry && typeof entry === "object") {
      const item = entry as Record<string, unknown>;
      const reason = String(item.reason ?? "Другое");
      reasons.set(reason, (reasons.get(reason) ?? 0) + Number(item._count ?? 0));
    }
  });
  const cards: Array<[string, unknown, string]> = [
    ["КЛИЕНТЫ", customers.activeCustomers, `новых за период: ${customers.registrations ?? "—"}`],
    ["ПОДПИСКИ", subscriptions.ACTIVE, "активных"],
    ["КУХНЯ", kitchen.producedPortions, "порций за период"],
    ["ДОСТАВКА", deliveryTotal ? `${Math.round(Number(delivery.DELIVERED ?? 0) / deliveryTotal * 100)}%` : "—", "доставлено"],
    ...(warehouseEnabled ? [["СКЛАД", inventory.balanceRows, "позиций на складе"] as [string, unknown, string]] : []),
    ["ДЕНЬГИ", finance.revenueKzt === undefined ? "—" : `${Number(finance.revenueKzt).toLocaleString("ru-RU")} ₸`, "оплачено за период"],
    ["ОБРАЩЕНИЯ", support.tickets, "за период"],
  ];
  return <section className={styles.analyticsBoard}>
    <div className={styles.analyticsPeriod}><span>Аналитика по сохранённым данным</span><strong>{summary.period && typeof summary.period === "object" ? `${periodDay((summary.period as Record<string, unknown>).from)} – ${periodDay((summary.period as Record<string, unknown>).to)}` : "Текущий период"}</strong></div>
    <div className={styles.analyticsCards}>{cards.map(([label, value, hint]) => <article key={String(label)}><small>{label}</small><strong>{value === undefined || value === null ? "—" : String(value)}</strong><span>{hint}</span></article>)}</div>
    <div className={styles.analyticsPanels}>
      <article><h2>Выручка по дням</h2>{revenueSeries.length ? <div className={styles.revenueChart}><svg viewBox="0 0 420 185"><title>Выручка по дням</title><path d="M22 160 H398 M22 95 H398 M22 30 H398" stroke="#e1eae4" strokeWidth="1"/><polygon points={`22,160 ${chartPoints} 398,160`} fill="#ddf0e4"/><polyline points={chartPoints} fill="none" stroke="#1f7a4f" strokeWidth="2.5" strokeLinejoin="round" strokeLinecap="round"/></svg><div><span>{revenueSeries[0]?.day}</span><span>{revenueSeries.at(-1)?.day}</span></div></div> : <p>За период нет оплат.</p>}</article>
      <article><h2>Доставки по интервалам</h2>{deliverySlots.length ? <div className={styles.analyticsBars}>{deliverySlots.map((slot, index) => <div key={index}><span>{slot.startMinutes === null || slot.endMinutes === null ? "—" : slotWindowLabel(slot.startMinutes, slot.endMinutes)}</span><div><i style={{ width: `${Math.max(3, slot.count / Math.max(1, ...deliverySlots.map((item) => item.count)) * 100)}%` }} /></div><b>{slot.count}</b></div>)}</div> : deliveryEntries.length ? <div className={styles.analyticsBars}>{deliveryEntries.map(([name, value]) => <div key={name}><span>{name.replaceAll("_", " ")}</span><div><i style={{ width: `${deliveryTotal ? Math.max(3, value / deliveryTotal * 100) : 0}%` }} /></div><b>{value}</b></div>)}</div> : <p>За период нет доставок.</p>}</article>
      <article><h2>Обращения по причинам</h2>{reasons.size ? <table><thead><tr><th>Причина</th><th>Всего</th></tr></thead><tbody>{[...reasons].map(([reason, value]) => <tr key={reason}><td>{staffFormat(reason, { key: "reason", label: "Причина" })}</td><td>{value}</td></tr>)}</tbody></table> : <p>За период нет обращений.</p>}</article>
      <article><h2>Подписки по статусам</h2>{subscriptionEntries.length ? <div className={styles.analyticsBars}>{subscriptionEntries.map(([name, value]) => <div key={name}><span>{staffFormat(name, { key: "status", label: "Статус", kind: "status" })}</span><div><i style={{ width: `${Math.max(3, value / Math.max(1, ...subscriptionEntries.map(([, count]) => count)) * 100)}%` }} /></div><b>{value}</b></div>)}</div> : <p>За период нет подписок.</p>}</article>
    </div>
  </section>;
}

function DeliveryDetail({ delivery, onClose }: { delivery: Record<string, unknown>; onClose: () => void }) {
  const events = (Array.isArray(delivery.events) ? delivery.events : []) as Array<Record<string, unknown>>;
  const attempt = (Array.isArray(delivery.deliveryAttempts) ? delivery.deliveryAttempts[0] : undefined) as Record<string, unknown> | undefined;
  const courier = attempt?.courierSnapshot as Record<string, unknown> | undefined;
  const tracking = attempt?.trackingSnapshot as Record<string, unknown> | undefined;
  const eta = attempt?.etaSnapshot as Record<string, unknown> | undefined;
  const owner = (delivery.household as Record<string, unknown> | undefined)?.owner as Record<string, unknown> | undefined;
  const address = delivery.addressSnapshot as Record<string, unknown> | undefined;
  const phone = String(owner?.phone ?? "");
  const [showPhone, setShowPhone] = useState(false);
  const trackingUrl = tracking?.url ?? tracking?.trackingUrl;
  return <aside className={styles.deliveryDetail}>
    <header><small>Доставка по заказу</small><button onClick={onClose} aria-label="Закрыть">×</button></header>
    <h2>Заказ № {String(delivery.id ?? "").slice(0, 8)}</h2>
    <div className={styles.paymentIdentity}><StatusBadge value={delivery.status} locale="ru" /><span>{staffFormat(staffValue(delivery, "slotSnapshot.label"), { key: "slotSnapshot.label", label: "Интервал" })} · {staffFormat(delivery.serviceDate, { key: "serviceDate", label: "Дата", kind: "date" })}</span></div>
    <div className={styles.detailFields}>
      <div><span>Адрес</span><strong>{staffFormat(staffValue(delivery, "addressSnapshot.address"), { key: "addressSnapshot.address", label: "Адрес" })}</strong></div>
      <div><span>Партнёр</span><strong>{String(attempt?.provider ?? "—")}{attempt?.providerReference ? ` · ${attempt.providerReference}` : ""}</strong></div>
      <div><span>Курьер</span><strong>{String(courier?.name ?? courier?.displayName ?? "Пока не назначен")}</strong></div>
    </div>
    <div className={styles.deliveryTimeline}><h3>История статусов</h3><p>Записывается автоматически, правке не подлежит.</p>{events.length ? events.map((event) => <div key={String(event.id)}><time>{staffFormat(event.createdAt, { key: "createdAt", label: "Время", kind: "date" })}</time><span><strong>{staffFormat(event.toStatus ?? event.type, { key: "status", label: "Статус", kind: "status" })}</strong><small>{String(event.reason ?? event.actorType ?? "Система")}</small></span></div>) : <p>Событий пока нет.</p>}</div>
    <div className={styles.deliveryTracking}><h3>Отслеживание партнёра</h3>{trackingUrl ? <a href={String(trackingUrl)} target="_blank" rel="noopener noreferrer">Открыть отслеживание</a> : <p>Партнёр не передал ссылку отслеживания.</p>}{eta?.eta ? <p>Прибытие по данным партнёра: {String(eta.eta)}</p> : <p>Время прибытия недоступно: партнёр пока не передал данные.</p>}</div>
    <div className={styles.deliveryContact}><h3>Контакты клиента</h3><strong>{[owner?.firstName, owner?.lastName].filter(Boolean).join(" ") || "—"}</strong><span>{showPhone ? phone : phone ? `${phone.slice(0, 5)} ••• ••-${phone.slice(-2)}` : "—"}</span><p>{String(address?.deliveryInstructions ?? address?.landmarks ?? "Комментарий к доставке отсутствует.")}</p><div><button onClick={() => setShowPhone((value) => !value)}>{showPhone ? "Скрыть номер" : "Показать номер"}</button>{phone && <a href={`tel:${phone}`}>Позвонить</a>}</div></div>
  </aside>;
}

function DeliveryBoard({ rows, selected, onSelect, loading, date, onDateChange }: { rows: Record<string, unknown>[]; selected?: Record<string, unknown>; onSelect: (row?: Record<string, unknown>) => void; loading: boolean; date: string; onDateChange: (date: string) => void }) {
  const lanes = [
    { label: "Упаковывается", statuses: ["SCHEDULED", "LOCKED", "IN_PRODUCTION", "COOKED", "PACKING"] },
    { label: "Готов к передаче", statuses: ["READY"] },
    { label: "Курьер вызван", statuses: ["DELIVERY_CREATED", "COURIER_ASSIGNED"] },
    { label: "В пути", statuses: ["COURIER_PICKED_UP", "ON_THE_WAY", "ARRIVED"] },
    { label: "Доставлен", statuses: ["DELIVERED"] },
  ];
  const problems = rows.filter((row) => ["DELIVERY_FAILED", "NO_ANSWER"].includes(String(row.status)));
  if (selected) return <section className={styles.deliverySelected}><button className={styles.deliveryBack} onClick={() => onSelect(undefined)}>← План на день</button><DeliveryDetail key={String(selected.id)} delivery={selected} onClose={() => onSelect(undefined)} /></section>;
  return <section className={styles.deliveryBoard}>
    <div className={styles.deliverySummary}><strong>{rows.length} доставок в текущей выборке</strong><label>Дата <input type="date" value={date} onChange={(event) => onDateChange(event.target.value)} /></label><span>Проблемные заказы · {problems.length}</span></div>
    <p className={styles.deliveryNote}>Упаковка не вызывает курьера сразу. Передача партнёру начинается отдельно после состояния «Готов к передаче».</p>
    {loading ? <div className={styles.state}>Загружаем доставки…</div> : <div className={styles.deliveryLanes}>
      {lanes.map((lane) => {
        const items = rows.filter((row) => lane.statuses.includes(String(row.status)));
        return <section key={lane.label} className={styles.deliveryLane}>
          <h2><span>{lane.label}</span><b>{items.length}</b></h2>
          {items.map((row) => <button key={String(row.id)} className={styles.deliveryTile} onClick={() => onSelect(row)}>
            <strong>Заказ · {staffFormat(row.serviceDate, { key: "serviceDate", label: "Дата", kind: "date" })}</strong>
            <span>{staffFormat(staffValue(row, "slotSnapshot.label"), { key: "slotSnapshot.label", label: "Интервал" })}</span>
            <span>{staffFormat(staffValue(row, "addressSnapshot.address"), { key: "addressSnapshot.address", label: "Адрес" })}</span>
            <StatusBadge value={row.status} locale="ru" />
          </button>)}
          {!items.length && <p className={styles.deliveryEmpty}>Нет заказов</p>}
        </section>;
      })}
    </div>}
    {problems.length > 0 && <div className={styles.deliveryProblems}><strong>Требуют решения · {problems.length}</strong>{problems.map((row) => <button key={String(row.id)} onClick={() => onSelect(row)}><StatusBadge value={row.status} locale="ru" /> <span>{staffFormat(row.serviceDate, { key: "serviceDate", label: "Дата", kind: "date" })}</span></button>)}</div>}
  </section>;
}

function NotificationEditor({ template, call, onSaved, onError }: { template: Record<string, unknown>; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void }) {
  const [title, setTitle] = useState(String(template.titleTemplate ?? ""));
  const [body, setBody] = useState(String(template.bodyTemplate ?? ""));
  const [reason, setReason] = useState("");
  const [saving, setSaving] = useState(false);
  async function save(status: "DRAFT" | "APPROVED") {
    if (!title.trim() || !body.trim() || reason.trim().length < 4) return;
    setSaving(true);
    try {
      await call("/staff/notification-templates", { method: "POST", body: JSON.stringify({ eventCode: template.eventCode, locale: template.locale, status, titleTemplate: title.trim(), bodyTemplate: body.trim(), reason: reason.trim() }) });
      await onSaved();
      onError(status === "DRAFT" ? "Черновик шаблона сохранён." : "Новая версия шаблона опубликована.");
    } catch (error) {
      onError(error instanceof Error ? error.message : "Не удалось сохранить шаблон");
    } finally {
      setSaving(false);
    }
  }
  return <div className={styles.notificationEditor}>
    <h3>Текст уведомления <span>{String(template.locale ?? "").toUpperCase()} · версия {String(template.version ?? "—")}</span></h3>
    <label>Заголовок пуша <small>{title.length} из 180</small><input value={title} onChange={(event) => setTitle(event.target.value)} maxLength={180} /></label>
    <label>Текст пуша <small>{body.length} из 500</small><textarea value={body} onChange={(event) => setBody(event.target.value)} maxLength={500} rows={4} /></label>
    <label>Причина изменения <input value={reason} onChange={(event) => setReason(event.target.value)} minLength={4} maxLength={500} placeholder="Укажите причину" /></label>
    <p>Не включайте в пуш сведения об аллергиях, здоровье и составе семьи: текст виден на экране блокировки.</p>
    <div className={styles.notificationPreview}><small>Предпросмотр · {String(template.locale ?? "").toUpperCase()}</small><strong>{title || "Заголовок"}</strong><span>{body || "Текст уведомления"}</span></div>
    <div className={styles.editorActions}><button type="button" className={styles.secondary} disabled={saving || !title.trim() || !body.trim() || reason.trim().length < 4} onClick={() => void save("DRAFT")}>Сохранить черновик</button><button type="button" disabled={saving || !title.trim() || !body.trim() || reason.trim().length < 4} onClick={() => void save("APPROVED")}>Опубликовать версию</button></div>
  </div>;
}

function NotificationBoard({ rows, selected, onSelect, call, onSaved, onError, loading }: { rows: Record<string, unknown>[]; selected?: Record<string, unknown>; onSelect: (row: Record<string, unknown>) => void; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void; loading: boolean }) {
  const codes = [...new Set(rows.map((row) => String(row.eventCode ?? "")))].filter(Boolean);
  const active = selected ?? rows[0];
  const activeCode = String(active?.eventCode ?? "");
  return <section className={styles.notificationBoard}>
    <aside className={styles.notificationList}><h2>Шаблоны уведомлений</h2>{loading ? <p>Загрузка шаблонов…</p> : codes.length ? codes.map((code) => {
      const variants = rows.filter((row) => row.eventCode === code);
      const preferred = variants.find((row) => row.locale === "ru" && row.status === "APPROVED") ?? variants.find((row) => row.locale === "ru") ?? variants[0]!;
      return <button key={code} className={activeCode === code ? styles.notificationListActive : ""} onClick={() => onSelect(preferred)}><strong>{String(preferred.titleTemplate ?? code)}</strong><small>{variants.map((row) => String(row.locale).toUpperCase()).filter((value, index, all) => all.indexOf(value) === index).join(" · ")} · {staffFormat(preferred.status, { key: "status", label: "Статус", kind: "status" })}</small></button>;
    }) : <p>Шаблонов пока нет.</p>}</aside>
    {active && <div className={styles.notificationWorkspace}>
      <div className={styles.notificationLanguages}><strong>{activeCode}</strong><div>{(["ru", "kk", "en"] as const).map((language) => {
        const variant = rows.filter((row) => row.eventCode === activeCode && row.locale === language).sort((a, b) => Number(b.version ?? 0) - Number(a.version ?? 0))[0];
        return <button key={language} className={String(active.locale) === language ? styles.activeLanguage : ""} onClick={() => onSelect(variant ?? { id: `${activeCode}-${language}-new`, eventCode: activeCode, locale: language, version: 0, status: "DRAFT", titleTemplate: "", bodyTemplate: "" })}>{language.toUpperCase()}</button>;
      })}</div></div>
      <NotificationEditor key={`${String(active.id)}-${String(active.locale)}`} template={active} call={call} onSaved={onSaved} onError={onError} />
    </div>}
  </section>;
}

function EmployeeRights({ employee }: { employee: Record<string, unknown> }) {
  const roleEntries = employee.roles as Array<{ role?: { permissions?: Array<{ permission?: { code?: string } }> } }> | undefined;
  const granted = new Set(roleEntries?.flatMap((entry) => entry.role?.permissions?.map((item) => item.permission?.code).filter((code): code is string => Boolean(code)) ?? []) ?? []);
  return <div className={styles.employeeRights}>
    <h3>Права по разделам</h3>
    <table><thead><tr><th>Раздел</th><th>Просмотр</th><th>Изменение</th></tr></thead><tbody>{staffNavigation.filter((item) => item.id !== "overview").map((item) => {
      const codes = item.sections.flatMap((id) => sections.filter((section) => section.id === id).map((section) => section.permission));
      const view = codes.some((code) => granted.has(code)) || granted.has("roles.manage");
      const edit = codes.some((code) => granted.has(code) && /\.(manage|edit|adjust|create)$/.test(code));
      return <tr key={item.id}><td>{item.label.ru}</td><td>{view ? "✓" : "—"}</td><td>{edit ? "✓" : "—"}</td></tr>;
    })}</tbody></table>
  </div>;
}

function BusinessCondition({ selected, rows }: { selected: Record<string, unknown>; rows: Record<string, unknown>[] }) {
  const related = rows.filter((row) => row.groupCode === selected.groupCode && row.key === selected.key);
  const approved = related.find((row) => row.status === "APPROVED");
  const draft = related.find((row) => row.status === "DRAFT");
  const asObject = (value: unknown): Record<string, unknown> => value === undefined || value === null ? {} : value && typeof value === "object" && !Array.isArray(value) ? value as Record<string, unknown> : { value };
  const current = asObject(approved?.value);
  const proposed = asObject(draft?.value);
  const keys = [...new Set([...Object.keys(current), ...Object.keys(proposed)])];
  const render = (value: unknown) => value === undefined || value === null ? "—" : typeof value === "object" ? JSON.stringify(value) : String(value);
  return <div className={styles.conditionCompare}>
    <h3>Действующее и черновик</h3>
    {draft && <p>Черновые значения не применяются к клиентам до утверждения.</p>}
    <table><thead><tr><th>Параметр</th><th>Действующее</th><th>Черновик</th></tr></thead><tbody>{keys.map((key) => <tr key={key}><td>{key}</td><td>{render(current[key])}</td><td>{render(proposed[key])}</td></tr>)}</tbody></table>
  </div>;
}

function AccessDenied({ title, permission, roles, onReturn, onRequest }: { title: string; permission: string; roles: string; onReturn: () => void; onRequest: (reason: string) => Promise<void> }) {
  const [reason, setReason] = useState("");
  const [sending, setSending] = useState(false);
  const [recorded, setRecorded] = useState(false);
  const [error, setError] = useState("");
  const permissionNames: Record<string, string> = { "refund.manage": "Платежи: просмотр", "inventory.manage": "Склад и закупки", "delivery.manage": "Доставки", "support.manage": "Поддержка", "reviews.manage": "Модерация отзывов", "notifications.manage": "Уведомления", "employees.manage": "Сотрудники", "audit.view": "Журнал действий", "analytics.view": "Аналитика" };
  async function submit(event: FormEvent) {
    event.preventDefault();
    if (reason.trim().length < 8) return;
    setSending(true);
    try { await onRequest(reason.trim()); setRecorded(true); setError(""); }
    catch (cause) { setError(cause instanceof Error ? cause.message : "Не удалось сохранить запрос"); }
    finally { setSending(false); }
  }
  return <div className={styles.accessBackdrop}><section className={styles.accessCard}>
    <div className={styles.accessIcon}>!</div>
    <h2>Нет доступа к разделу «{title}»</h2>
    <p>Раздел открыт сотрудникам с отдельным правом. Доступ не выдаётся автоматически.</p>
    <div className={styles.accessFacts}><div><small>НУЖНО ПРАВО</small><strong>{permissionNames[permission] ?? permission}</strong></div><div><small>ВАША РОЛЬ</small><strong>{roles || "Сотрудник"}</strong></div></div>
    <form onSubmit={(event) => void submit(event)}><label>Зачем нужен доступ<textarea value={reason} onChange={(event) => setReason(event.target.value)} minLength={8} maxLength={500} rows={3} placeholder="Опишите рабочую задачу" /></label><div><button type="button" className={styles.secondary} onClick={onReturn}>На главную</button><button type="submit" disabled={sending || reason.trim().length < 8 || recorded}>{recorded ? "Запрос записан" : "Запросить доступ"}</button></div></form>
    {recorded && <p className={styles.accessNotice}>Запрос сохранён в журнале действий. Владелец может рассмотреть его; право пока не выдано.</p>}
    {error && <p className={styles.accessError}>{error}</p>}
  </section></div>;
}

function PurchaseDetail({ purchase, call, onSaved, onError }: { purchase: Record<string, unknown>; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void }) {
  const items = (Array.isArray(purchase.items) ? purchase.items : []) as Array<Record<string, unknown>>;
  const [quantities, setQuantities] = useState<Record<string, string>>({});
  const [saving, setSaving] = useState<string>();
  const receivedInput = (item: Record<string, unknown>) => Number(item.canonicalQuantity) > 0 ? Number(item.receivedQuantity ?? 0) * Number(item.orderedQuantity ?? 0) / Number(item.canonicalQuantity) : 0;
  async function receive(item: Record<string, unknown>) {
    const id = String(item.id);
    const quantity = Number(quantities[id]);
    const remaining = Number(item.orderedQuantity) - receivedInput(item);
    if (!(quantity > 0 && quantity <= remaining)) return;
    setSaving(id);
    try {
      await call(`/staff/kitchen/purchases/items/${id}/receive`, { method: "POST", body: JSON.stringify({ quantity, unit: item.inputUnit, idempotencyKey: `staff-receive-${crypto.randomUUID()}` }) });
      setQuantities((current) => ({ ...current, [id]: "" }));
      await onSaved();
      onError("Приёмка строки сохранена. Остатки обновлены.");
    } catch (error) { onError(error instanceof Error ? error.message : "Приёмка не сохранена"); }
    finally { setSaving(undefined); }
  }
  return <div className={styles.receivingDetail}>
    <h3>Строки приёмки</h3>
    {items.map((item) => {
      const id = String(item.id);
      const remaining = Number(item.orderedQuantity) - receivedInput(item);
      return <div key={id}><strong>{String((item.ingredient as Record<string, unknown> | undefined)?.nameRu ?? "Ингредиент")}</strong><small>{String((item.storageLocation as Record<string, unknown> | undefined)?.name ?? "—")}</small><span>По накладной: {Number(item.orderedQuantity).toLocaleString("ru-RU")} {String(item.inputUnit)} · принято: {receivedInput(item).toLocaleString("ru-RU", { maximumFractionDigits: 2 })} {String(item.inputUnit)}</span>{remaining > 0 && <div><input type="number" min="0.001" max={remaining} step="any" value={quantities[id] ?? ""} onChange={(event) => setQuantities((current) => ({ ...current, [id]: event.target.value }))} placeholder={`Осталось ${remaining.toLocaleString("ru-RU", { maximumFractionDigits: 2 })}`} aria-label={`Принято: ${String((item.ingredient as Record<string, unknown> | undefined)?.nameRu ?? "Ингредиент")}`} /><button disabled={saving === id || !(Number(quantities[id]) > 0 && Number(quantities[id]) <= remaining)} onClick={() => void receive(item)}>Принять</button></div>}</div>;
    })}
    {!items.length && <p>Строки заявки пока не добавлены.</p>}
  </div>;
}

function SupportConversation({ thread }: { thread: Record<string, unknown> }) {
  const messages = (Array.isArray(thread.messages) ? thread.messages : []) as Array<Record<string, unknown>>;
  return <div className={styles.supportConversation}><h3>Переписка по обращению</h3>{messages.length ? messages.map((message) => <div key={String(message.id)} className={String(message.authorType).toUpperCase() === "EMPLOYEE" ? styles.staffMessage : styles.customerMessage}><small>{String(message.authorType).toUpperCase() === "EMPLOYEE" ? "Сотрудник" : String(message.authorType).toUpperCase() === "SYSTEM" ? "Система" : "Клиент"} · {staffFormat(message.createdAt, { key: "createdAt", label: "Время", kind: "date" })}</small><p>{String(message.body ?? "")}</p></div>) : <p>Сообщений пока нет.</p>}</div>;
}

function PromoEditor({ promo, call, onSaved, onError }: { promo: Record<string, unknown>; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void }) {
  const [code, setCode] = useState(String(promo.code ?? ""));
  const [mechanic, setMechanic] = useState(String(promo.mechanic ?? "PERCENT_DISCOUNT"));
  const [value, setValue] = useState(promo.value == null ? "" : String(promo.mechanic === "PERCENT_DISCOUNT" ? Number(promo.value) / 100 : promo.value));
  const [status, setStatus] = useState(String(promo.status ?? "DRAFT"));
  const [from, setFrom] = useState(String(promo.validFrom ?? "").slice(0, 10));
  const [to, setTo] = useState(String(promo.validTo ?? "").slice(0, 10));
  const [limit, setLimit] = useState(promo.totalUseLimit == null ? "" : String(promo.totalUseLimit));
  const [perHousehold, setPerHousehold] = useState(String(promo.perHouseholdUseLimit ?? 1));
  const [firstOnly, setFirstOnly] = useState(Boolean(promo.firstSubscriptionOnly));
  const [minSubtotal, setMinSubtotal] = useState(String(promo.minSubtotalKzt ?? 0));
  const [saving, setSaving] = useState(false);
  async function save(event: FormEvent) {
    event.preventDefault();
    if (code.trim().length < 2 || Number(value) <= 0) return;
    setSaving(true);
    try {
      await call("/staff/stage4-config/promos", { method: "POST", body: JSON.stringify({ code: code.trim().toUpperCase(), mechanic, value: mechanic === "PERCENT_DISCOUNT" ? Math.round(Number(value) * 100) : Number(value), status, ...(from ? { validFrom: from } : {}), ...(to ? { validTo: to } : {}), ...(limit ? { totalUseLimit: Number(limit) } : {}), perHouseholdUseLimit: Number(perHousehold), firstSubscriptionOnly: firstOnly, minSubtotalKzt: Number(minSubtotal) }) });
      await onSaved();
      onError("Промокод сохранён.");
    } catch (error) { onError(error instanceof Error ? error.message : "Промокод не сохранён"); }
    finally { setSaving(false); }
  }
  return <form className={styles.promoEditor} onSubmit={(event) => void save(event)}>
    <h3>{promo.id === "new" ? "Новый промокод" : "Условия промокода"}</h3>
    <label>Код<input value={code} onChange={(event) => setCode(event.target.value.toUpperCase())} minLength={2} maxLength={64} required /></label>
    <div className={styles.promoFields}><label>Тип скидки<select value={mechanic} onChange={(event) => { setMechanic(event.target.value); setValue(""); }}><option value="PERCENT_DISCOUNT">Процент</option><option value="FIXED_DISCOUNT">Сумма, ₸</option><option value="BONUS_GRANT">Бонусы</option></select></label><label>{mechanic === "PERCENT_DISCOUNT" ? "Размер, %" : "Размер"}<input type="number" min={mechanic === "PERCENT_DISCOUNT" ? "0.01" : "1"} step={mechanic === "PERCENT_DISCOUNT" ? "0.01" : "1"} value={value} onChange={(event) => setValue(event.target.value)} required /></label></div>
    <div className={styles.promoFields}><label>Начало<input type="date" value={from} onChange={(event) => setFrom(event.target.value)} /></label><label>Конец<input type="date" min={from || undefined} value={to} onChange={(event) => setTo(event.target.value)} /></label></div>
    <div className={styles.promoFields}><label>Всего использований<input type="number" min="1" value={limit} onChange={(event) => setLimit(event.target.value)} placeholder="Без лимита" /></label><label>На семью<input type="number" min="1" value={perHousehold} onChange={(event) => setPerHousehold(event.target.value)} required /></label></div>
    <label>Минимальная сумма, ₸<input type="number" min="0" value={minSubtotal} onChange={(event) => setMinSubtotal(event.target.value)} /></label>
    <label className={styles.promoCheck}><input type="checkbox" checked={firstOnly} onChange={(event) => setFirstOnly(event.target.checked)} /> Только первая подписка</label>
    <label>Публикация<select value={status} onChange={(event) => setStatus(event.target.value)}><option value="DRAFT">Черновик</option><option value="ACTIVE">Действует</option><option value="DEMO">Демо</option></select></label>
    <button type="submit" disabled={saving || code.trim().length < 2 || Number(value) <= 0 || (Boolean(from) && Boolean(to) && to < from)}>Сохранить промокод</button>
  </form>;
}

function ClubEditor({ tier, call, onSaved, onError }: { tier: Record<string, unknown>; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void }) {
  const [nameRu, setNameRu] = useState(String(tier.nameRu ?? ""));
  const [nameKk, setNameKk] = useState(String(tier.nameKk ?? ""));
  const [nameEn, setNameEn] = useState(String(tier.nameEn ?? ""));
  const [threshold, setThreshold] = useState(String(tier.thresholdPaidCycles ?? 0));
  const [multiplier, setMultiplier] = useState(String(tier.bonusMultiplierBps ?? 10000));
  const [status, setStatus] = useState(String(tier.status ?? "DRAFT"));
  const [saving, setSaving] = useState(false);
  async function save(event: FormEvent) {
    event.preventDefault();
    if (!nameRu.trim() || !nameKk.trim() || !nameEn.trim()) return;
    setSaving(true);
    try {
      await call("/staff/stage4-config/club-tiers", { method: "POST", body: JSON.stringify({ code: tier.code, nameRu: nameRu.trim(), nameKk: nameKk.trim(), nameEn: nameEn.trim(), status, thresholdPaidCycles: Number(threshold), bonusMultiplierBps: Number(multiplier) }) });
      await onSaved();
      onError("Условия уровня CLUB сохранены.");
    } catch (error) { onError(error instanceof Error ? error.message : "Уровень CLUB не сохранён"); }
    finally { setSaving(false); }
  }
  return <form className={styles.promoEditor} onSubmit={(event) => void save(event)}>
    <h3>Условия уровня CLUB</h3>
    <label>Название · RU<input value={nameRu} onChange={(event) => setNameRu(event.target.value)} required /></label>
    <div className={styles.promoFields}><label>Название · KK<input value={nameKk} onChange={(event) => setNameKk(event.target.value)} required /></label><label>Название · EN<input value={nameEn} onChange={(event) => setNameEn(event.target.value)} required /></label></div>
    <div className={styles.promoFields}><label>Оплаченных циклов<input type="number" min="0" step="1" value={threshold} onChange={(event) => setThreshold(event.target.value)} required /></label><label>Множитель бонусов, bps<input type="number" min="0" step="1" value={multiplier} onChange={(event) => setMultiplier(event.target.value)} required /></label></div>
    <label>Статус<select value={status} onChange={(event) => setStatus(event.target.value)}><option value="DRAFT">Черновик</option><option value="ACTIVE">Действует</option><option value="DEMO">Демо</option></select></label>
    <button type="submit" disabled={saving}>Сохранить уровень</button>
  </form>;
}

function AddonEditor({ addon, categories, call, onSaved, onError }: { addon: Record<string, unknown>; categories: Array<{ id: string; nameRu: string }>; call: (path: string, init?: RequestInit) => Promise<unknown>; onSaved: () => Promise<void>; onError: (message: string) => void }) {
  const creating = addon.id === "new";
  const [code, setCode] = useState(String(addon.code ?? ""));
  const [nameRu, setNameRu] = useState(String(addon.nameRu ?? ""));
  const [nameKk, setNameKk] = useState(String(addon.nameKk ?? ""));
  const [nameEn, setNameEn] = useState(String(addon.nameEn ?? ""));
  const [price, setPrice] = useState(String(addon.priceKzt ?? ""));
  const [categoryId, setCategoryId] = useState(String(addon.categoryId ?? ""));
  const [composition, setComposition] = useState(String(addon.compositionRu ?? ""));
  const [photoUrl, setPhotoUrl] = useState(String(addon.photoUrl ?? ""));
  const [reason, setReason] = useState("Обновление карточки дополнения");
  const [saving, setSaving] = useState(false);
  const allergenNames = staffValue(addon, "allergens");
  async function save(active: boolean) {
    if (nameRu.trim().length < 2 || code.trim().length < 2 || !Number.isInteger(Number(price)) || Number(price) < 0 || reason.trim().length < 4) return;
    setSaving(true);
    try {
      await call(creating ? "/staff/addons" : `/staff/addons/${addon.id}`, { method: creating ? "POST" : "PATCH", body: JSON.stringify({ code: code.trim().toUpperCase(), nameRu: nameRu.trim(), ...(nameKk.trim() ? { nameKk: nameKk.trim() } : {}), ...(nameEn.trim() ? { nameEn: nameEn.trim() } : {}), priceKzt: Number(price), ...(categoryId ? { categoryId } : {}), ...(composition.trim() ? { compositionRu: composition.trim() } : {}), ...(photoUrl.trim() ? { photoUrl: photoUrl.trim() } : {}), active, reason: reason.trim() }) });
      await onSaved();
      onError(active ? "Дополнение опубликовано." : "Черновик дополнения сохранён.");
    } catch (error) { onError(error instanceof Error ? error.message : "Дополнение не сохранено"); }
    finally { setSaving(false); }
  }
  return <div className={styles.addonEditor}>
    <div className={styles.addonPhoto}><div className={styles.addonPhotoPreview}>{photoUrl ? <Image src={photoUrl} alt="Фото дополнения" fill unoptimized /> : <span aria-hidden="true">▧</span>}</div><label>Ссылка на фото<input type="url" value={photoUrl} onChange={(event) => setPhotoUrl(event.target.value)} placeholder="https://…" /></label></div>
    {creating && <label>Код товара<input value={code} onChange={(event) => setCode(event.target.value.toUpperCase())} maxLength={64} placeholder="ADDON_CODE" /></label>}
    <div className={styles.promoFields}><label>Название<input value={nameRu} onChange={(event) => setNameRu(event.target.value)} maxLength={160} /></label><label>Цена, ₸<input type="number" min="0" step="1" value={price} onChange={(event) => setPrice(event.target.value)} /></label></div>
    <label>Категория<select value={categoryId} onChange={(event) => setCategoryId(event.target.value)}><option value="">Без категории</option>{categories.map((category) => <option key={category.id} value={category.id}>{category.nameRu}</option>)}</select></label>
    <label>Состав<textarea value={composition} onChange={(event) => setComposition(event.target.value)} rows={3} maxLength={1000} /></label>
    <div className={styles.addonAllergens}><small>АЛЛЕРГЕНЫ ИЗ СОСТАВА</small><p>{String(allergenNames ?? "нет")}</p></div>
    <details className={styles.addonLanguages}><summary>Названия на других языках</summary><label>Қазақша<input value={nameKk} onChange={(event) => setNameKk(event.target.value)} maxLength={160} placeholder="По умолчанию — русское название" /></label><label>English<input value={nameEn} onChange={(event) => setNameEn(event.target.value)} maxLength={160} placeholder="По умолчанию — русское название" /></label></details>
    <label>Причина изменения<input value={reason} onChange={(event) => setReason(event.target.value)} minLength={4} maxLength={500} /></label>
    <div className={styles.addonPublish}><span className={styles.addonToggle} aria-hidden="true">{addon.active ? "●" : "○"}</span><div><strong>Опубликован: {addon.active ? "да" : "нет"}</strong><small>{addon.verified ? "Клиенты видят только опубликованные товары" : "Для публикации требуется проверенный состав"}</small></div></div>
    <div className={styles.addonActions}><button type="button" disabled={saving} onClick={() => void save(false)}>Сохранить черновик</button><button type="button" disabled={saving || !addon.verified} onClick={() => void save(true)}>Опубликовать</button></div>
  </div>;
}

function PaymentDetail({ payment }: { payment: Record<string, unknown> }) {
  const purchase = payment.purchase as Record<string, unknown> | undefined;
  const quote = purchase?.quote as Record<string, unknown> | undefined;
  const lines = (Array.isArray(quote?.lines) ? quote.lines : []) as Array<Record<string, unknown>>;
  const receipt = (Array.isArray(purchase?.receipts) ? purchase.receipts[0] : undefined) as Record<string, unknown> | undefined;
  const money = (value: unknown) => `${Number(value ?? 0).toLocaleString("ru-RU")} ₸`;
  const cash = Number(purchase?.cashKzt ?? 0);
  const bonus = Number(purchase?.bonusKzt ?? 0);
  return <div className={styles.paymentDetail}>
    <div className={styles.paymentIdentity}><StatusBadge value={payment.status} locale="ru" /><span>{staffFormat(payment.createdAt, { key: "createdAt", label: "Время", kind: "date" })} · {String(staffValue(payment, "customerName") ?? "—")}</span></div>
    <h3>Состав покупки</h3>
    {lines.length ? lines.map((line) => <div className={styles.paymentLine} key={String(line.id)}><span>{String(line.description ?? "Позиция")}{Number(line.quantity ?? 1) > 1 ? ` × ${line.quantity}` : ""}</span><strong>{money(line.totalKzt)}</strong></div>) : <p>Состав покупки не сохранён в детализации.</p>}
    <div className={styles.paymentLine}><span>Итого до скидок</span><strong>{money(quote?.subtotalKzt)}</strong></div>
    <h3>Скидки и бонусы</h3>
    <div className={styles.paymentLine}><span>Скидка</span><strong>−{money(quote?.discountKzt)}</strong></div>
    <div className={styles.paymentLine}><span>Списано бонусов CLUB</span><strong>−{money(bonus)}</strong></div>
    <div className={styles.paymentLine}><span>Остаток картой</span><strong>{money(cash)}</strong></div>
    <div className={styles.paymentTotal}><span>Итого к оплате</span><strong>{money(cash + bonus)}</strong><small>{String(staffValue(payment, "paymentMethodName") ?? "—")}</small></div>
    <h3>Чек</h3>
    {receipt ? <div className={styles.paymentReceipt}><span>{receipt.externalDocumentRef ? `Чек № ${receipt.externalDocumentRef}` : receipt.fiscal ? "Фискальный чек" : "Чек ожидается"}</span>{Boolean(receipt.documentUrl) && <a href={String(receipt.documentUrl)} target="_blank" rel="noopener noreferrer">Открыть чек</a>}</div> : <p>Чек ещё не зарегистрирован.</p>}
    <p className={styles.paymentFootnote}>Возврат оформляется в разделе «Возвраты» по правилам оплаченного заказа.</p>
  </div>;
}

function RefundDetail({ refund }: { refund: Record<string, unknown> }) {
  const money = (value: unknown) => `${Number(value ?? 0).toLocaleString("ru-RU")} ₸`;
  const provider = refund.providerResponseSnapshot as Record<string, unknown> | undefined;
  return <div className={styles.paymentDetail}>
    <div className={styles.paymentIdentity}><StatusBadge value={refund.status} locale="ru" /><span>{staffFormat(refund.createdAt, { key: "createdAt", label: "Время", kind: "date" })} · {String(staffValue(refund, "customerName") ?? "—")}</span></div>
    <h3>Основание</h3><p>{String(refund.reason ?? "—")}</p>
    <div className={styles.refundAmounts}><div><small>На карту</small><strong>{money(refund.cashKzt)}</strong></div><div><small>Бонусами CLUB</small><strong>{money(refund.bonusKzt)}</strong></div></div>
    <div className={styles.paymentTotal}><span>Итого к возврату</span><strong>{money(staffValue(refund, "refundTotal"))}</strong></div>
    <p className={styles.paymentFootnote}>Возврат сохраняет историю прошлых доставок. Статус обновляется после ответа платёжного провайдера.</p>
    {Boolean(provider?.message) && <div className={styles.refundProviderError}><strong>Ответ банка</strong><p>{String(provider?.message)}</p></div>}
  </div>;
}

function KitchenBoard({
  locale,
  rows,
  loading,
  sectionId,
  onNavigate,
  onSelect,
}: {
  locale: UiLocale;
  rows: Record<string, unknown>[];
  loading: boolean;
  sectionId: string;
  onNavigate: (section: string) => void;
  onSelect: (row: Record<string, unknown>) => void;
}) {
  const [today] = useState(() => new Date());
  const text = kitchenCopy[locale];
  const statuses = rows.map((row) =>
    String(
      row.status ?? row.state ?? row.productionStatus ?? row.packingStatus ?? "",
    ).toUpperCase(),
  );
  const ready = statuses.filter((status) =>
    ["READY", "COMPLETED", "PACKED", "PRINTED", "DONE"].some((value) =>
      status.includes(value),
    ),
  ).length;
  const progress = statuses.filter((status) =>
    ["IN_PROGRESS", "COOKING", "ASSEMBLING", "PROCESSING"].some((value) =>
      status.includes(value),
    ),
  ).length;
  const attention = statuses.filter((status) =>
    ["FAILED", "BLOCKED", "INCOMPLETE", "MISSING", "LOW"].some((value) =>
      status.includes(value),
    ),
  ).length;
  const now = new Intl.DateTimeFormat(locale, {
    weekday: "long",
    day: "numeric",
    month: "long",
    timeZone: "Asia/Almaty",
  }).format(today);
  const taskTitle = (row: Record<string, unknown>, index: number) =>
    short(
      row.nameRu ??
        row.nameKk ??
        row.name ??
        row.mealName ??
        row.recipeName ??
        row.code ??
        `${text.queue} ${index + 1}`,
    );
  const taskMeta = (row: Record<string, unknown>) =>
    [row.serviceDate, row.quantity, row.portions, row.status]
      .filter((value) => value !== undefined && value !== null)
      .map(short)
      .join(" · ");

  return (
    <section className={styles.kitchenBoard}>
      <div className={styles.kitchenHero}>
        <div className={styles.kitchenHeroCopy}>
          <p className={styles.eyebrow}>{text.eyebrow}</p>
          <h2>{text.title}</h2>
          <p>{text.body}</p>
          <div className={styles.shiftStatus}>
            <span />
            {text.live} · {now}
          </div>
        </div>
        <div className={styles.kitchenMark} aria-hidden="true">
          <Image
            src="/brand/jantok-mark.png"
            alt=""
            width={210}
            height={210}
            priority
          />
        </div>
      </div>

      <div className={styles.kitchenStats}>
        {[
          [text.all, rows.length, "01"],
          [text.ready, ready, "02"],
          [text.progress, progress, "03"],
          [text.attention, attention, "04"],
        ].map(([label, value, number], index) => (
          <article
            className={`${styles.kitchenStat} ${index === 3 ? styles.kitchenAlert : ""}`}
            key={String(label)}
          >
            <span>{number}</span>
            <strong>{value}</strong>
            <small>{label}</small>
          </article>
        ))}
      </div>

      <div className={styles.workflowCard}>
        <div className={styles.sectionHeading}>
          <div>
            <p className={styles.eyebrow}>JANTOK FLOW</p>
            <h3>{text.flow}</h3>
          </div>
          <span>
            {rows.length} {text.tasks}
          </span>
        </div>
        <div className={styles.workflowSteps}>
          {kitchenSections.map((id, index) => (
            <button
              key={id}
              className={id === sectionId ? styles.activeStep : styles.step}
              onClick={() => onNavigate(id)}
            >
              <span>0{index + 1}</span>
              <strong>{sectionCopy[id][locale]}</strong>
            </button>
          ))}
        </div>
      </div>

      <div className={styles.queueHeader}>
        <h3>{text.queue}</h3>
        <span>{loading ? "…" : `${rows.length} ${text.tasks}`}</span>
      </div>
      {loading ? (
        <div className={styles.kitchenEmpty}>…</div>
      ) : rows.length === 0 ? (
        <div className={styles.kitchenEmpty}>{text.empty}</div>
      ) : (
        <div className={styles.taskGrid}>
          {rows.slice(0, 8).map((row, index) => (
            <button
              className={styles.taskCard}
              key={String(row.id ?? index)}
              onClick={() => onSelect(row)}
            >
              <span className={styles.taskNumber}>
                {String(index + 1).padStart(2, "0")}
              </span>
              <div>
                <strong>{taskTitle(row, index)}</strong>
                <small>{taskMeta(row) || text.details}</small>
              </div>
              <span className={styles.taskArrow}>↗</span>
            </button>
          ))}
        </div>
      )}
    </section>
  );
}

export default function Home() {
  const [locale, setLocale] = useState<UiLocale>("ru");
  const [phone, setPhone] = useState("");
  const [today] = useState(() => new Date());
  const [code, setCode] = useState("");
  const [password, setPassword] = useState("");
  const [enrollPassword, setEnrollPassword] = useState(false);
  const [firstName, setFirstName] = useState("");
  const [lastName, setLastName] = useState("");
  const [accessToken, setAccessToken] = useState<string>();
  const [employee, setEmployee] = useState<Employee>();
  const [loggingOut, setLoggingOut] = useState(false);
  const [sectionId, setSectionId] = useState("dashboard");
  const [deniedSectionId, setDeniedSectionId] = useState<string>();
  const [rows, setRows] = useState<Record<string, unknown>[]>([]);
  const [summary, setSummary] = useState<Record<string, unknown>>();
  const [selected, setSelected] = useState<Record<string, unknown>>();
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [actionReason, setActionReason] = useState("");
  const [customReason, setCustomReason] = useState("");
  const [replyText, setReplyText] = useState("");
  const [inventoryMovements, setInventoryMovements] = useState<Record<string, unknown>[]>([]);
  const [addonCategories, setAddonCategories] = useState<Array<{ id: string; nameRu: string }>>([]);
  const [stockAction, setStockAction] = useState<"WASTE" | "CORRECTION_MINUS" | "CORRECTION_PLUS">("WASTE");
  const [stockQuantity, setStockQuantity] = useState("");
  const [stockReason, setStockReason] = useState("");
  const [deliveryDate, setDeliveryDate] = useState(() => new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Almaty", year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date()));
  const [page, setPage] = useState(1);
  const [sortKey, setSortKey] = useState("");
  const [descending, setDescending] = useState(false);
  const [loading, setLoading] = useState(false);
  const [loadError, setLoadError] = useState(false);
  const [message, setMessage] = useState("");
  const [settingGroup, setSettingGroup] = useState("CUTOFF");
  const [settingKey, setSettingKey] = useState("POLICY");
  const [settingStatus, setSettingStatus] = useState("DRAFT");
  const [settingReason, setSettingReason] = useState(
    "Проверенная версия бизнес-настройки",
  );
  const [settingJson, setSettingJson] = useState(
    JSON.stringify(
      {
        timezone: "Asia/Almaty",
        menuMinutes: 780,
        paymentMinutes: 780,
        skipMinutes: 840,
        addressMinutes: 840,
        deliveryMinutes: 840,
        standaloneAddonMinutes: 900,
        kitchenLockMinutes: 905,
        serviceDaysPerCycle: 30,
        maxPauseCalendarDays: 30,
      },
      null,
      2,
    ),
  );
  const [exportType, setExportType] = useState("FINANCIAL");
  const [exportFormat, setExportFormat] = useState("XLSX");
  const loadGeneration = useRef(0);
  const refreshFailed = useRef(false);
  const deviceId = "jantok-admin-browser";
  const c = copy[locale];
  useEffect(() => {
    const saved = window.localStorage.getItem("jantok-admin-locale");
    const timeout = window.setTimeout(() => {
      if (saved === "kk" || saved === "ru" || saved === "en") {
        setLocale(saved);
        document.documentElement.lang = saved;
      }
    }, 0);
    return () => window.clearTimeout(timeout);
  }, []);
  function selectLocale(value: UiLocale) {
    setLocale(value);
    window.localStorage.setItem("jantok-admin-locale", value);
    document.documentElement.lang = value;
  }
  const localeSelect = (
    <select
      value={locale}
      onChange={(event) => selectLocale(event.target.value as UiLocale)}
      aria-label="Language"
    >
      <option value="kk">Қазақша</option>
      <option value="ru">Русский</option>
      <option value="en">English</option>
    </select>
  );

  const permissions = useMemo(
    () =>
      new Set(
        employee?.roles.flatMap((item) =>
          item.role.permissions.map((entry) => entry.permission.code),
        ) ?? [],
      ),
    [employee],
  );
  const allowedSections = useMemo(
    () => sections.filter((section) => permissions.has(section.permission)),
    [permissions],
  );
  const current =
    allowedSections.find((section) => section.id === sectionId) ??
    allowedSections[0] ??
    sections[0];

  const call = useCallback(
    async (path: string, init?: RequestInit) => {
      if (!accessToken) throw new Error("Требуется вход");
      const response = await fetch(`${api}${path}`, {
        ...init,
        headers: {
          authorization: `Bearer ${accessToken}`,
          "content-type": "application/json",
          "x-request-id": crypto.randomUUID(),
          ...init?.headers,
        },
      });
      const result = (response.headers.get("content-type") ?? "").includes(
        "application/json",
      )
        ? await response.json()
        : await response.blob();
      if (!response.ok)
        throw new Error(result?.error?.message ?? `HTTP ${response.status}`);
      return result;
    },
    [accessToken],
  );

  const load = useCallback(async (quiet = false) => {
    if (!accessToken) return;
    const generation = ++loadGeneration.current;
    if (!quiet) { setLoading(true); setLoadError(false); setMessage(""); }
    try {
      const endpoint =
        current.endpoint ??
        `/staff/resources/${current.id}?page=${page}&pageSize=25${current.id === "deliveries" ? `&date=${deliveryDate}` : ""}`;
      const result = await call(endpoint);
      if (generation !== loadGeneration.current) return;
      if (refreshFailed.current) { refreshFailed.current = false; setMessage(""); }
      const editing = quiet && document.activeElement?.matches("input, textarea, select");
      if (Array.isArray(result)) {
        setRows(result);
        setSummary(undefined);
        setSelected((previous) => editing ? previous : current.id === "deliveries" && !quiet ? undefined : result.find((row) => row.id === previous?.id) ?? result[0]);
      } else if (Array.isArray(result.items)) {
        setRows(result.items);
        setSummary(undefined);
        setSelected((previous) => editing ? previous : current.id === "deliveries" && !quiet ? undefined : result.items.find((row: Record<string, unknown>) => row.id === previous?.id) ?? result.items[0]);
      } else {
        setRows([]);
        setSummary(result);
        setSelected(undefined);
      }
    } catch (error) {
      if (generation !== loadGeneration.current) return;
      if (quiet) { refreshFailed.current = true; setMessage(error instanceof Error ? error.message : "Не удалось обновить данные. Повторим автоматически."); return; }
      setRows([]);
      setSummary(undefined);
      setSelected(undefined);
      setLoadError(true);
      setMessage(error instanceof Error ? error.message : "Ошибка загрузки");
    } finally {
      if (generation === loadGeneration.current) setLoading(false);
    }
  }, [accessToken, call, current, page, deliveryDate]);
  useEffect(() => {
    const timeout = window.setTimeout(() => void load(), 0);
    const refresh = window.setInterval(() => { if (document.visibilityState === "visible") void load(true); }, 5000);
    return () => { window.clearTimeout(timeout); window.clearInterval(refresh); loadGeneration.current += 1; };
  }, [load]);
  useEffect(() => {
    if (sectionId !== "inventory" || !selected?.ingredientId) return;
    let active = true;
    const timeout = window.setTimeout(() => {
      void call(`/staff/inventory/${selected.ingredientId}/movements`)
        .then((result) => { if (active) setInventoryMovements(Array.isArray(result) ? result : []); })
        .catch(() => { if (active) setInventoryMovements([]); });
    }, 0);
    return () => { active = false; window.clearTimeout(timeout); };
  }, [sectionId, selected?.ingredientId, call]);
  useEffect(() => {
    if (sectionId !== "addons" || !accessToken) return;
    let active = true;
    void call("/staff/addon-categories")
      .then((result) => { if (active) setAddonCategories(Array.isArray(result) ? result : []); })
      .catch(() => { if (active) setAddonCategories([]); });
    return () => { active = false; };
  }, [sectionId, accessToken, call]);

  async function logout() {
    if (loggingOut) return;
    setLoggingOut(true);
    let failed = false;
    try {
      await call("/auth/sessions/current", { method: "DELETE", signal: AbortSignal.timeout(10000) });
    } catch {
      failed = true;
    } finally {
      loadGeneration.current += 1;
      setAccessToken(undefined);
      setEmployee(undefined);
      setPhone("");
      setPassword("");
      setCode("");
      setFirstName("");
      setLastName("");
      setEnrollPassword(false);
      setRows([]);
      setSummary(undefined);
      setSelected(undefined);
      setInventoryMovements([]);
      setActionReason("");
      setCustomReason("");
      setReplyText("");
      setDeniedSectionId(undefined);
      setMessage(failed ? c.logoutOffline : "");
      setLoggingOut(false);
    }
  }

  async function requestOtp() {
    const response = await fetch(`${api}/auth/otp/request`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ phone, deviceId }),
    });
    setMessage(response.ok ? "Код отправлен" : "Не удалось запросить код");
  }
  async function login(event: FormEvent) {
    event.preventDefault();
    try {
      const response = await fetch(`${api}/auth/otp/verify`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          phone,
          code,
          ...(enrollPassword ? { password } : { staffPassword: password }),
          ...(enrollPassword ? { firstName, lastName } : {}),
          deviceId,
          deviceName: "Admin browser",
        }),
      });
      const result = await response.json();
      if (!response.ok)
        throw new Error(result.error?.message ?? "Ошибка входа");
      setPassword("");
      if (enrollPassword) {
        setCode("");
        setEnrollPassword(false);
        setMessage(c.enrollmentDone);
        return;
      }
      const token = result.accessToken as string;
      const staffResponse = await fetch(`${api}/staff/me`, {
        headers: { authorization: `Bearer ${token}` },
      });
      const staff = await staffResponse.json();
      if (!staffResponse.ok)
        throw new Error(staff.error?.message ?? "Нет доступа персонала");
      setAccessToken(token);
      setEmployee(staff);
      const granted = new Set<string>(
        (staff as Employee).roles.flatMap((item) =>
          item.role.permissions.map((entry) => entry.permission.code),
        ),
      );
      setSectionId(
        sections.find((section) => granted.has(section.permission))?.id ??
          "dashboard",
      );
      setMessage("");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Ошибка входа");
    }
  }
  async function saveSetting(event: FormEvent) {
    event.preventDefault();
    try {
      await call("/staff/settings", {
        method: "POST",
        body: JSON.stringify({
          groupCode: settingGroup,
          key: settingKey,
          status: settingStatus,
          value: JSON.parse(settingJson),
          reason: settingReason,
          idempotencyKey: `admin-setting-${crypto.randomUUID()}`,
        }),
      });
      setMessage(
        "Версия сохранена; APPROVED сразу доступна mobile runtime config.",
      );
      await load();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Ошибка настройки");
    }
  }
  async function createExport(event: FormEvent) {
    event.preventDefault();
    try {
      await call("/staff/analytics/exports", {
        method: "POST",
        body: JSON.stringify({ reportType: exportType, format: exportFormat }),
      });
      setMessage(
        "Экспорт построен из сохранённых данных и доступен владельцу job 7 дней.",
      );
      await load();
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Ошибка экспорта");
    }
  }
  async function rowAction(row: Record<string, unknown>) {
    try {
      if (sectionId === "customers") {
        if (actionReason.trim().length < 8) return;
        await call(`/staff/customers/${row.id}/block`, {
          method: "PATCH",
          body: JSON.stringify({ blocked: true, reason: actionReason.trim() }),
        });
      } else if (sectionId === "reviews") {
        const reason = actionReason === "Другая причина" ? customReason.trim() : actionReason.trim();
        if (reason.length < 4) return;
        await call(`/staff/reviews/${row.id}`, {
          method: "PATCH",
          body: JSON.stringify({ action: "HIDE", reason }),
        });
      } else if (sectionId === "support") {
        if (!replyText.trim()) return;
        await call(`/staff/support/threads/${row.id}/messages`, {
          method: "POST",
          body: JSON.stringify({
            body: replyText.trim(),
            clientMessageId: `admin-${crypto.randomUUID()}`,
            attachments: [],
          }),
        });
      }
      setActionReason("");
      setCustomReason("");
      setReplyText("");
      await load();
      setMessage("Операция выполнена и сохранена.");
    } catch (error) {
      setMessage(
        error instanceof Error ? error.message : "Операция не выполнена",
      );
    }
  }

  async function submitStockAction(event: FormEvent) {
    event.preventDefault();
    if (!selected?.ingredientId || !selected.storageLocationId || Number(stockQuantity) <= 0 || stockReason.trim().length < 3) return;
    const ingredientId = String(selected.ingredientId);
    const storageLocationId = String(selected.storageLocationId);
    const quantity = Number(stockQuantity);
    const unit = String(staffValue(selected, "ingredient.inventoryUnit") ?? "");
    const idempotencyKey = `staff-stock-${crypto.randomUUID()}`;
    try {
      if (stockAction === "WASTE") {
        await call("/staff/kitchen/inventory/waste", { method: "POST", body: JSON.stringify({ ingredientId, storageLocationId, quantity, unit, reason: stockReason.trim(), wasteDate: new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Almaty", year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date()), idempotencyKey }) });
      } else {
        await call("/staff/kitchen/inventory/movements", { method: "POST", body: JSON.stringify({ ingredientId, type: "CORRECTION", quantity, unit, ...(stockAction === "CORRECTION_MINUS" ? { sourceLocationId: storageLocationId } : { targetLocationId: storageLocationId }), reason: stockReason.trim(), idempotencyKey }) });
      }
      setStockQuantity("");
      setStockReason("");
      await load();
      setMessage("Движение сохранено. Остатки обновлены.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "Не удалось сохранить движение");
    }
  }

  const visibleRows = useMemo(() => {
    const needle = search.trim().toLowerCase();
    const matching = needle
      ? rows.filter((row) => JSON.stringify(row).toLowerCase().includes(needle))
      : rows;
    const filtered = statusFilter === "all" ? matching : matching.filter((row) => {
      if (statusFilter === "LOW_STOCK") return staffRowStatus(row) === "LOW_STOCK";
      return String(staffRowStatus(row)).toUpperCase() === statusFilter;
    });
    if (!sortKey) return filtered;
    return [...filtered].sort(
      (left, right) =>
        (descending ? -1 : 1) *
        short(staffValue(left, sortKey)).localeCompare(short(staffValue(right, sortKey)), "ru", {
          numeric: true,
        }),
    );
  }, [rows, search, statusFilter, sortKey, descending]);
  const columns = useMemo(() => {
    if (staffColumns[sectionId]) return sectionId === "meals" ? staffColumns[sectionId].map(column => ({...column,label:columnLabel(column.key,locale)})) : staffColumns[sectionId];
    const keys = new Set<string>();
    visibleRows
      .slice(0, 20)
      .forEach((row) => Object.keys(row).forEach((key) => keys.add(key)));
    // Resource identifiers are still used as stable React/action keys, but are
    // not useful (and are easy to copy accidentally) in the operational UI.
    // Relations that need a human-facing value are returned by the API as a
    // name/phone/status field instead of exposing another UUID column.
    return [...keys]
      .filter(
        (key) =>
          key !== "id" &&
          !key.endsWith("Id") &&
          !key.endsWith("Ids") &&
          !key.startsWith("providerOperation"),
      )
      .slice(0, 8).map((key): StaffColumn => ({ key, label: columnLabel(key, locale) }));
  }, [visibleRows, sectionId, locale]);
  const statusOptions = useMemo(() => {
    const counts = new Map<string, number>();
    rows.forEach((row) => {
      const value = staffRowStatus(row);
      if (value !== undefined) {
        const key = String(value).toUpperCase();
        counts.set(key, (counts.get(key) ?? 0) + 1);
      }
    });
    return [...counts.entries()].slice(0, 3);
  }, [rows]);

  if (!accessToken || !employee)
    return (
      <main className={styles.loginPage}>
        <form className={styles.loginCard} onSubmit={login}>
          <div className={styles.loginBrand}>
            <Image
              src="/brand/jantok-logo-full.png"
              alt="JANTOK — С заботой каждый день"
              width={220}
              height={216}
              priority
            />
          </div>
          <p className={styles.eyebrow}>JANTOK FOOD · STAFF</p>
          <h1>{c.admin}</h1>
          {localeSelect}
          <label>
            {c.phone}
            <input
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              required
            />
          </label>
          <button
            type="button"
            className={styles.secondary}
            onClick={requestOtp}
          >
            {c.getOtp}
          </button>
          <label>
            {c.code}
            <input
              value={code}
              onChange={(e) => setCode(e.target.value)}
              inputMode="numeric"
              required
            />
          </label>
          <label>
            {c.password}
            <input
              type="password"
              autoComplete="current-password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              minLength={8}
              required
            />
          </label>
          <label>
            <input
              type="checkbox"
              checked={enrollPassword}
              onChange={(e) => setEnrollPassword(e.target.checked)}
            />
            {c.enrollPassword}
          </label>
          {enrollPassword && (
            <>
              <label>
                {c.firstName}
                <input value={firstName} onChange={(e) => setFirstName(e.target.value)} required />
              </label>
              <label>
                {c.lastName}
                <input value={lastName} onChange={(e) => setLastName(e.target.value)} required />
              </label>
            </>
          )}
          <button type="submit">{c.login}</button>
          {message && <p className={styles.message}>{message}</p>}
        </form>
      </main>
    );

  const visibleNavigation = staffNavigation;
  const activeNavigation =
    visibleNavigation.find((item) => item.id === deniedSectionId || (!deniedSectionId && item.sections.includes(sectionId))) ??
    visibleNavigation[0];
  const sectionTabs = activeNavigation && !deniedSectionId
    ? activeNavigation.sections.flatMap((id) => allowedSections.find((section) => section.id === id) ?? [])
    : [];
  return (
    <main className={styles.shell}>
      <aside className={styles.sidebar}>
        <div className={styles.brand}>
          <span>
            <svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M19.5 4.5C11.4 4.3 5.8 6.4 5.2 13.1c-.3 3.1 1.5 5.6 4.3 5.7 6.7.2 9.8-5.8 10-14.3Z" stroke="white" strokeWidth="1.55" strokeLinejoin="round"/><path d="M6.9 17.5c2.6-3.6 5.1-5.9 9.2-8.1M10.9 12.8l-2.7-1.6M13.5 10.5l.5 3.1" stroke="white" strokeWidth="1.25" strokeLinecap="round"/></svg>
          </span>
          <div>
            <strong>JANTOK</strong>
            <small>Food · панель сотрудников</small>
          </div>
        </div>
        <div className={styles.identity}>
          <span className={styles.avatar}>{employee.user?.firstName?.[0] ?? "С"}{employee.user?.lastName?.[0] ?? ""}</span>
          <div><strong>{[employee.user?.firstName, employee.user?.lastName].filter(Boolean).join(" ") || employee.phone}</strong><small>{employee.roles.map((item) => item.role.name).join(", ")}</small></div>
        </div>
        <nav aria-label={c.admin}>
          {visibleNavigation.map((item) => (
            <button
              key={item.id}
              className={item.id === activeNavigation?.id ? styles.activeNav : styles.navButton}
              onClick={() => {
                const first = item.sections.flatMap((id) => allowedSections.find((section) => section.id === id) ?? [])[0];
                if (!first) { setDeniedSectionId(item.id); setMessage(""); return; }
                setDeniedSectionId(undefined);
                setSectionId(first.id);
                setPage(1);
                setSearch("");
                setStatusFilter("all");
              }}
            >
              <StaffNavIcon path={item.icon} />
              <span>{item.label[locale]}</span>
            </button>
          ))}
        </nav>
        <button type="button" className={styles.logoutButton} onClick={() => void logout()} disabled={loggingOut}>
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M10 4H4v16h6M14 8l4 4-4 4M8 12h10" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" /></svg>
          {loggingOut ? c.loggingOut : c.logout}
        </button>
      </aside>
      <section className={styles.workspace}>
        <header className={styles.topbar}>
          <div className={styles.topbarMain}>
            <h1>{activeNavigation?.label[locale] ?? sectionLabel(current, locale)}</h1>
            {sectionTabs.length > 1 && (
              <nav className={styles.sectionTabs} aria-label={activeNavigation?.label[locale]}>
                {sectionTabs.map((item) => (
                  <button
                    key={item.id}
                    className={item.id === sectionId ? styles.activeTab : styles.tab}
                    onClick={() => {
                      setSectionId(item.id);
                      setPage(1);
                      setSearch("");
                      setStatusFilter("all");
                    }}
                  >
                    {sectionLabel(item, locale)}
                  </button>
                ))}
              </nav>
            )}
          </div>
          <div className={styles.headerActions}>
            <time className={styles.headerDate} dateTime={today.toISOString()}>{new Intl.DateTimeFormat(locale, { weekday: "short", day: "numeric", month: "short", year: "numeric", timeZone: "Asia/Almaty" }).format(today)}</time>
            <button className={styles.headerRefresh} onClick={() => void load()} aria-label={c.refresh} title={c.refresh}>↻</button>
            {localeSelect}
          </div>
        </header>
        {message && (
          <div className={styles.notice}>
            {message}
            <button onClick={() => setMessage("")}>×</button>
          </div>
        )}
        {deniedSectionId ? <AccessDenied key={deniedSectionId} title={activeNavigation?.label[locale] ?? "Раздел"} permission={sections.find((section) => section.id === activeNavigation?.sections[0])?.permission ?? "дополнительное право"} roles={employee.roles.map((entry) => entry.role.name).join(", ")} onReturn={() => { setDeniedSectionId(undefined); setSectionId(allowedSections.find((section) => section.id === "dashboard")?.id ?? allowedSections[0]?.id ?? "dashboard"); }} onRequest={async (reason) => { await call("/staff/access-requests", { method: "POST", body: JSON.stringify({ permission: sections.find((section) => section.id === activeNavigation?.sections[0])?.permission, reason }) }); }} /> : <>
        {sectionId === "settings" && (
          <form className={styles.actionPanel} onSubmit={saveSetting}>
            <div>
              <h2>{c.newSetting}</h2>
              <p>{c.secretWarning}</p>
            </div>
            <label>
              {c.group}
              <select
                value={settingGroup}
                onChange={(e) => setSettingGroup(e.target.value)}
              >
                {[
                  "CUTOFF",
                  "PRICING",
                  "CLUB",
                  "DELIVERY",
                  "LOYALTY",
                  "REFUND",
                  "SUPPORT",
                  "JOBS",
                ].map((v) => (
                  <option key={v}>{v}</option>
                ))}
              </select>
            </label>
            <label>
              {c.key}
              <input
                value={settingKey}
                onChange={(e) => setSettingKey(e.target.value.toUpperCase())}
                required
              />
            </label>
            <label>
              {c.status}
              <select
                value={settingStatus}
                onChange={(e) => setSettingStatus(e.target.value)}
              >
                <option>DRAFT</option>
                <option>DEMO</option>
                <option>APPROVED</option>
              </select>
            </label>
            <label className={styles.wide}>
              JSON
              <textarea
                value={settingJson}
                onChange={(e) => setSettingJson(e.target.value)}
                rows={8}
                required
              />
            </label>
            <label className={styles.wide}>
              {c.reason}
              <input
                value={settingReason}
                onChange={(e) => setSettingReason(e.target.value)}
                minLength={4}
                required
              />
            </label>
            <button type="submit">{c.save}</button>
          </form>
        )}
        {sectionId === "exports" && (
          <form className={styles.actionPanel} onSubmit={createExport}>
            <div>
              <h2>{c.protectedExport}</h2>
              <p>{c.exportHint}</p>
            </div>
            <label>
              {c.report}
              <select
                value={exportType}
                onChange={(e) => setExportType(e.target.value)}
              >
                {[
                  "FINANCIAL",
                  "KITCHEN",
                  "INVENTORY",
                  "CUSTOMERS",
                  "SUBSCRIPTIONS",
                  "DELIVERY",
                  "WASTE",
                  "MEALS",
                ].map((v) => (
                  <option key={v}>{v}</option>
                ))}
              </select>
            </label>
            <label>
              {c.format}
              <select
                value={exportFormat}
                onChange={(e) => setExportFormat(e.target.value)}
              >
                <option>XLSX</option>
                <option>CSV</option>
              </select>
            </label>
            <button type="submit">{c.create}</button>
          </form>
        )}
        {kitchenSections.includes(sectionId) && (
          <KitchenBoard
            locale={locale}
            rows={visibleRows}
            loading={loading}
            sectionId={sectionId}
            onNavigate={(id) => {
              setSectionId(id);
              setPage(1);
              setSearch("");
            }}
            onSelect={setSelected}
          />
        )}
        {sectionId === "notifications" ? <NotificationBoard rows={rows} selected={selected} onSelect={setSelected} call={call} onSaved={load} onError={setMessage} loading={loading} /> : sectionId === "deliveries" ? <DeliveryBoard rows={rows} selected={selected} onSelect={setSelected} loading={loading} date={deliveryDate} onDateChange={(date) => { setDeliveryDate(date); setPage(1); }} /> : summary && sectionId === "analytics" ? <AnalyticsBoard summary={summary} /> : summary ? (
          <>
            <div className={styles.summaryMeta}>
              {summary.generatedAt != null && <span>{columnLabel("generatedAt", locale)}: {summaryValue("generatedAt", summary.generatedAt, locale)}</span>}
              {summary.source != null && <span>{summaryValue("source", summary.source, locale)}</span>}
            </div>
            <section className={styles.summaryGrid}>
              {Object.entries(summary).filter(([key]) => key !== "generatedAt" && key !== "source").map(([key, value]) => (
                <article key={key} className={styles.metric}>
                  <small>{columnLabel(key, locale)}</small>
                  <strong>{summaryValue(key, value, locale)}</strong>
                </article>
              ))}
            </section>
          </>
        ) : (
          <div className={styles.contentGrid}>
          <section className={styles.tableCard}>
            <div className={styles.toolbar}>
              <input
                type="search"
                placeholder={sectionId === "inventory" ? "Поиск ингредиента" : sectionId === "support" ? "Поиск обращения" : c.search}
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
              <div className={styles.filterChips} aria-label="Фильтр по статусу">
                <button className={statusFilter === "all" ? styles.chipActive : styles.chip} onClick={() => setStatusFilter("all")}>Все · {rows.length}</button>
                {statusOptions.map(([value, count]) => <button key={value} className={statusFilter === value ? styles.chipActive : styles.chip} onClick={() => setStatusFilter(value)}>{staffFormat(value, { key: "status", label: "Статус", kind: "status" })} · {count}</button>)}
              </div>
              {sectionId === "promocodes" && permissions.has("loyalty.manage") && <button className={styles.newRecord} onClick={() => setSelected({ id: "new", code: "", mechanic: "PERCENT_DISCOUNT", status: "DRAFT" })}>Создать промокод</button>}
              {sectionId === "addons" && permissions.has("menu.edit") && <button className={styles.newRecord} onClick={() => setSelected({ id: "new", active: false })}>Новое дополнение</button>}
            </div>
            {loading ? (
              <div className={styles.skeletonState}><p>{c.loading}</p>{Array.from({ length: 8 }, (_, index) => <div key={index}><i /><i /><i /><i /></div>)}</div>
            ) : loadError ? (
              <div className={styles.emptyState}><span>!</span><h3>Не удалось загрузить {sectionLabel(current, locale).toLowerCase()}</h3><p>Сервер не ответил. Повторите запрос.</p><button onClick={() => void load()}>Повторить</button></div>
            ) : visibleRows.length === 0 ? (
              <div className={styles.emptyState}><span>○</span><h3>Пока нет записей</h3><p>{c.noData}</p>{(search || statusFilter !== "all") && <button onClick={() => { setSearch(""); setStatusFilter("all"); }}>Сбросить фильтры</button>}</div>
            ) : (
              <div className={styles.tableScroll}>
                <table>
                  <thead>
                    <tr>
                      {columns.map((column) => (
                        <th key={column.key}>
                          <button
                            onClick={() => {
                              if (sortKey === column.key)
                                setDescending(!descending);
                              else {
                                setSortKey(column.key);
                                setDescending(false);
                              }
                            }}
                          >
                            {column.label}
                            {sortKey === column.key
                              ? descending
                                ? " ↓"
                                : " ↑"
                              : ""}
                          </button>
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {visibleRows.map((row, index) => (
                      <tr
                        key={String(row.id ?? index)}
                        className={selected === row ? styles.selectedRow : undefined}
                        onClick={() => { setSelected(row); setActionReason(""); setCustomReason(""); setReplyText(""); }}
                      >
                        {columns.map((column) => (
                          <td key={column.key} title={column.kind === "image" ? undefined : staffFormat(staffValue(row, column.key, locale), column, locale)}>
                            {column.kind === "image" ? (typeof row.photoUrl === "string" && /^(https?:\/\/|\/)/.test(row.photoUrl) ? <Image unoptimized src={row.photoUrl} alt={staffTitle(sectionId,row,locale)} width={64} height={48} className={styles.mealThumbnail} /> : "—") : column.kind === "status" ? <StatusBadge value={staffValue(row, column.key, locale)} locale={locale} /> : staffFormat(staffValue(row, column.key, locale), column, locale)}
                          </td>
                        ))}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
            <footer className={styles.pagination}>
              <button
                disabled={page === 1}
                onClick={() => setPage((v) => Math.max(1, v - 1))}
              >
                ← {c.back}
              </button>
              <button
                disabled={rows.length < 25}
                onClick={() => setPage((v) => v + 1)}
              >
                {c.next} →
              </button>
            </footer>
          </section>
          {selected && (
            <aside className={styles.detailCard}>
              <header>
                <small>{sectionId === "inventory" ? "Карточка ингредиента" : c.details}</small>
                <button onClick={() => setSelected(undefined)} aria-label={c.back}>×</button>
              </header>
              <h2>{selected.id === "new" ? sectionId === "addons" ? "Новое дополнение" : "Новый промокод" : sectionId === "payments" ? `Платёж ${String(selected.id).slice(0, 8)}` : sectionId === "refunds" ? `Возврат ${String(selected.id).slice(0, 8)}` : staffTitle(sectionId, selected, locale)}</h2>
              {sectionId === "inventory" && <>
                <p className={styles.detailSubtitle}>{staffFormat(staffValue(selected, "storageLocation.name"), { key: "storageLocation.name", label: "Хранение" })} · {staffFormat(staffValue(selected, "supplier.name"), { key: "supplier.name", label: "Поставщик" })}</p>
                <div className={styles.stockStats}>
                  <div><small>Фактический остаток</small><strong>{staffFormat(staffValue(selected, "onHandQuantity"), { key: "onHandQuantity", label: "Факт", kind: "number" })}</strong><span>{staffFormat(staffValue(selected, "ingredient.inventoryUnit"), { key: "ingredient.inventoryUnit", label: "Ед." })}</span></div>
                  <div><small>Доступный остаток</small><strong>{staffFormat(staffValue(selected, "availableQuantity"), { key: "availableQuantity", label: "Доступно", kind: "number" })}</strong><span>{staffFormat(staffValue(selected, "ingredient.inventoryUnit"), { key: "ingredient.inventoryUnit", label: "Ед." })}</span></div>
                </div>
                {["LOW_STOCK", "WARNING_STOCK"].includes(String(staffRowStatus(selected))) && <p className={styles.stockWarning}>Доступный остаток ниже минимального уровня: {staffFormat(staffValue(selected, "ingredient.minimumLevel"), { key: "ingredient.minimumLevel", label: "Порог", kind: "number" })} {staffFormat(staffValue(selected, "ingredient.inventoryUnit"), { key: "ingredient.inventoryUnit", label: "Ед." })}.</p>}
                <div className={styles.stockHistory}>
                  <h3>Движение остатков <small>последние 6</small></h3>
                  {inventoryMovements.length ? inventoryMovements.map((entry) => <div key={String(entry.id)}><span><b>{staffFormat(entry.type, { key: "type", label: "Тип", kind: "status" })}</b><small>{staffFormat(entry.occurredAt, { key: "occurredAt", label: "Время", kind: "date" })}{entry.reason ? ` · ${entry.reason}` : ""}</small></span><strong>{Number(entry.quantity).toLocaleString("ru-RU")} {String(entry.canonicalUnit ?? "")}</strong></div>) : <p>Движений по ингредиенту пока нет.</p>}
                </div>
                <form className={styles.stockForm} onSubmit={submitStockAction}>
                  <h3>Списание или корректировка</h3>
                  <div className={styles.stockModes}>
                    <button type="button" className={stockAction === "WASTE" ? styles.chipActive : styles.chip} onClick={() => setStockAction("WASTE")}>Списание</button>
                    <button type="button" className={stockAction !== "WASTE" ? styles.chipActive : styles.chip} onClick={() => setStockAction("CORRECTION_MINUS")}>Корректировка</button>
                  </div>
                  {stockAction !== "WASTE" && <select value={stockAction} onChange={(event) => setStockAction(event.target.value as "CORRECTION_MINUS" | "CORRECTION_PLUS")} aria-label="Направление корректировки"><option value="CORRECTION_MINUS">Уменьшить</option><option value="CORRECTION_PLUS">Увеличить</option></select>}
                  <div className={styles.stockInputs}><input type="number" min="0.001" step="any" value={stockQuantity} onChange={(event) => setStockQuantity(event.target.value)} placeholder="Количество" aria-label="Количество" /><span>{staffFormat(staffValue(selected, "ingredient.inventoryUnit"), { key: "ingredient.inventoryUnit", label: "Ед." })}</span></div>
                  <textarea value={stockReason} onChange={(event) => setStockReason(event.target.value)} placeholder="Причина — обязательно" rows={2} aria-label="Причина" />
                  <button type="submit" disabled={!selected.ingredientId || !selected.storageLocationId || Number(stockQuantity) <= 0 || stockReason.trim().length < 3}>Провести</button>
                </form>
              </>}
              {sectionId !== "inventory" && sectionId !== "addons" && sectionId !== "payments" && sectionId !== "refunds" && selected.id !== "new" && <div className={styles.detailFields}>
                {columns.filter((column) => column.kind !== "image" && (sectionId !== "inventory" || !["onHandQuantity", "availableQuantity"].includes(column.key))).map((column) => (
                    <div key={column.key}>
                      <span>{column.label}</span>
                      <strong>{column.kind === "status" ? <StatusBadge value={staffValue(selected, column.key)} locale={locale} /> : staffFormat(staffValue(selected, column.key, locale), column, locale)}</strong>
                    </div>
                  ))}
              </div>}
              {(sectionId === "meals" || sectionId === "addons") && typeof selected.photoUrl === "string" && /^(https?:\/\/|\/)/.test(selected.photoUrl) && <Image unoptimized src={selected.photoUrl} alt={staffTitle(sectionId, selected, locale)} width={420} height={280} style={{width:"100%",height:"auto",borderRadius:20,objectFit:"cover"}} />}
              {sectionId === "meals" && <p className={styles.detailSubtitle}>{((selected.translations as Array<{locale:string;description?:string}> | undefined)?.find(item=>item.locale===locale) ?? (selected.translations as Array<{locale:string;description?:string}> | undefined)?.find(item=>item.locale==="ru"))?.description}</p>}
              {sectionId === "subscriptions" && <details><summary>Календарь питания и переносы</summary><div className={styles.detailFields}>{((selected.serviceDays as Array<Record<string,unknown>> | undefined) ?? []).map((day) => <div key={String(day.id)}><span>{staffFormat(day.serviceDate,{key:"serviceDate",label:"Дата",kind:"date"})}{day.transferredFrom ? ` · перенесён с ${staffFormat(day.transferredFrom,{key:"serviceDate",label:"Дата",kind:"date"})}` : ""}</span><StatusBadge value={day.status} locale={locale} /></div>)}</div></details>}
              {sectionId === "members" && <div className={styles.detailFields}>
                {[
                  { key: "birthDate", label: "Дата рождения", kind: "date" as const },
                  { key: "profile.heightCm", label: "Рост, см" },
                  { key: "profile.weightKg", label: "Вес, кг" },
                  { key: "profile.goal", label: "Цель питания" },
                  { key: "profile.dietType.nameRu", label: "Тип питания" },
                  { key: "profile.activityLevel.nameRu", label: "Активность" },
                  { key: "foodPreferenceNames", label: "Предпочтения" },
                  { key: "profile.notes", label: "Примечание" },
                ].map((column) => <div key={column.key}><span>{column.label}</span><strong>{staffFormat(staffValue(selected, column.key, locale), column, locale)}</strong></div>)}
              </div>}
              {sectionId === "tasks" && <div className={styles.detailSubtitle}><p>{String(((selected.details as Record<string, unknown> | undefined)?.reviewTexts as string[] | undefined)?.join(", ") ?? "Проверьте ограничения участника")}</p><p>Свяжитесь с клиентом через поддержку. Неподтверждённое ограничение блокирует неподходящий рацион.</p></div>}
              {sectionId === "reviews" && <div className={styles.recordAction}>
                <h3>Модерация отзыва</h3>
                <p>Выберите основание. Решение и имя сотрудника сохраняются в журнале.</p>
                {["Содержит персональные данные", "Оскорбления или спам", "Не относится к блюду", "Другая причина"].map((reason) => <label className={styles.reasonOption} key={reason}><input type="radio" name="review-reason" value={reason} checked={actionReason === reason} onChange={() => setActionReason(reason)} />{reason}</label>)}
                {actionReason === "Другая причина" && <textarea value={customReason} onChange={(event) => setCustomReason(event.target.value)} placeholder="Укажите причину" />}
                <button disabled={!actionReason || (actionReason === "Другая причина" && customReason.trim().length < 4) || String(selected.status).toUpperCase() === "HIDDEN"} onClick={() => void rowAction(selected)}>Скрыть отзыв</button>
              </div>}
              {sectionId === "purchases" && <PurchaseDetail key={String(selected.id)} purchase={selected} call={call} onSaved={load} onError={setMessage} />}
              {sectionId === "support" && <SupportConversation thread={selected} />}
              {sectionId === "support" && <div className={styles.recordAction}>
                <h3>Ответ клиенту</h3>
                <textarea value={replyText} onChange={(event) => setReplyText(event.target.value)} placeholder="Напишите ответ по обращению" rows={4} />
                <button disabled={!replyText.trim()} onClick={() => void rowAction(selected)}>Отправить ответ</button>
              </div>}
              {sectionId === "customers" && permissions.has("users.edit") && <div className={styles.recordAction}>
                <h3>Блокировка клиента</h3>
                <p>Причина обязательна, от 8 символов. Действие будет записано в журнал.</p>
                <textarea value={actionReason} onChange={(event) => setActionReason(event.target.value)} placeholder="Укажите причину" rows={3} />
                <button disabled={actionReason.trim().length < 8 || String(selected.status).toUpperCase() === "BLOCKED"} onClick={() => void rowAction(selected)}>Заблокировать</button>
              </div>}
              {sectionId === "employees" && <EmployeeRights employee={selected} />}
              {sectionId === "settings" && <BusinessCondition selected={selected} rows={rows} />}
              {sectionId === "promocodes" && permissions.has("loyalty.manage") && <PromoEditor key={String(selected.id)} promo={selected} call={call} onSaved={load} onError={setMessage} />}
              {sectionId === "club" && permissions.has("loyalty.manage") && <ClubEditor key={String(selected.id)} tier={selected} call={call} onSaved={load} onError={setMessage} />}
              {sectionId === "addons" && permissions.has("menu.edit") && <AddonEditor key={String(selected.id)} addon={selected} categories={addonCategories} call={call} onSaved={load} onError={setMessage} />}
              {sectionId === "payments" && <PaymentDetail payment={selected} />}
              {sectionId === "refunds" && <RefundDetail refund={selected} />}
            </aside>
          )}
          </div>
        )}
        </>}
      </section>
    </main>
  );
}
