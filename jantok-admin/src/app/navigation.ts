export type UiLocale = "kk" | "ru" | "en";
type Text = Record<UiLocale, string>;

export type Section = {
  id: string;
  label: Text;
  permission: string;
  icon: string;
  endpoint?: string;
  hint?: Text;
};
export type SectionGroup = { id: string; label?: Text; sections: Section[] };

/** Warehouse and purchasing are frozen until the kitchen keeps stock in the system. */
export const warehouseEnabled = process.env.NEXT_PUBLIC_WAREHOUSE_ENABLED === "true";

const text = (ru: string, kk: string, en: string): Text => ({ ru, kk, en });

const warehouse: SectionGroup = {
  id: "warehouse",
  label: text("Склад", "Қойма", "Warehouse"),
  sections: [
    { id: "inventory", label: text("Остатки", "Қойма қалдығы", "Stock"), permission: "inventory.manage", icon: "M3 7l9-4 9 4v10l-9 4-9-4z M3 7l9 4 9-4 M12 11v10" },
    { id: "purchases", label: text("Закупки", "Сатып алу", "Purchases"), permission: "inventory.manage", icon: "M4 5h2l2 11h10l2-8H7 M9 20h.01 M17 20h.01" },
    { id: "suppliers", label: text("Поставщики", "Жеткізушілер", "Suppliers"), permission: "inventory.manage", icon: "M3 20V9l6 4V9l6 4V5h6v15z" },
    { id: "waste", label: text("Списания", "Есептен шығару", "Waste"), permission: "inventory.manage", icon: "M5 7h14 M9 7V4h6v3 M7 7l1 13h8l1-13" },
  ],
};

/** The sidebar, top to bottom. Sections a person has no permission for are hidden. */
export const sectionGroups: SectionGroup[] = [
  {
    id: "home",
    sections: [
      { id: "dashboard", label: text("Главная", "Басты бет", "Home"), permission: "analytics.view", endpoint: "/staff/dashboard", icon: "M4 11l8-7 8 7v9H4z M10 20v-6h4v6" },
    ],
  },
  {
    id: "daily",
    label: text("Каждый день", "Күн сайын", "Every day"),
    sections: [
      { id: "deliveries", label: text("Доставка", "Жеткізу", "Delivery"), permission: "delivery.manage", icon: "M2 7h12v10H2z M14 10h4l4 4v3h-8 M5 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4 M18 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4", hint: text("Выбирается день питания: рационы на него привозят накануне вечером.", "Тамақтану күні таңдалады: рациондар алдыңғы күні кешке жеткізіледі.", "Pick the meal date: food for it is delivered the evening before.") },
      { id: "kitchen", label: text("Кухня", "Ас үй", "Kitchen"), permission: "kitchen.manage", icon: "M4 11h16l-2 9H6z M8 11V6 M12 11V4 M16 11V6" },
      { id: "support", label: text("Обращения", "Өтініштер", "Support"), permission: "support.manage", icon: "M4 5h16v12H9l-5 4z" },
      { id: "tasks", label: text("Проверка аллергий", "Аллергияны тексеру", "Allergy checks"), permission: "support.manage", icon: "M12 3l8 3v6c0 5-3 8-8 10-5-2-8-5-8-10V6z M12 8v5 M12 16h.01" },
    ],
  },
  {
    id: "clients",
    label: text("Клиенты", "Клиенттер", "Customers"),
    sections: [
      { id: "customers", label: text("Клиенты", "Клиенттер", "Customers"), permission: "users.view", icon: "M4 20v-1a6 6 0 0 1 12 0v1 M10 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8 M17 11a3 3 0 0 1 3 3v3" },
      { id: "subscriptions", label: text("Подписки", "Жазылымдар", "Subscriptions"), permission: "subscriptions.edit", icon: "M4 6h16v14H4z M4 10h16 M8 3v4 M16 3v4" },
      { id: "reviews", label: text("Отзывы", "Пікірлер", "Reviews"), permission: "reviews.manage", icon: "M12 4l2.5 5 5.5.8-4 3.9.9 5.5-4.9-2.6-4.9 2.6.9-5.5-4-3.9 5.5-.8z" },
    ],
  },
  {
    id: "food",
    label: text("Меню", "Мәзір", "Menu"),
    sections: [
      { id: "menus", label: text("Меню по дням", "Күндер бойынша мәзір", "Menu by day"), permission: "menu.edit", icon: "M5 3h14v18H5z M8 8h8 M8 12h8 M8 16h5" },
      { id: "meals", label: text("Блюда", "Тағамдар", "Dishes"), permission: "menu.edit", icon: "M3 12h18a9 9 0 0 1-18 0z M12 8V4 M8 8V6 M16 8V6" },
      { id: "addons", label: text("Дополнения", "Қосымшалар", "Add-ons"), permission: "menu.edit", icon: "M4 4h16v16H4z M12 8v8 M8 12h8" },
    ],
  },
  ...(warehouseEnabled ? [warehouse] : []),
  {
    id: "money",
    label: text("Деньги", "Қаржы", "Money"),
    sections: [
      { id: "payments", label: text("Платежи", "Төлемдер", "Payments"), permission: "refund.manage", icon: "M3 6h18v12H3z M3 10h18 M7 15h4" },
      { id: "refunds", label: text("Возвраты", "Қайтарымдар", "Refunds"), permission: "refund.manage", icon: "M9 6L4 11l5 5 M4 11h10a6 6 0 0 1 0 12" },
      { id: "promocodes", label: text("Промокоды", "Промокодтар", "Promo codes"), permission: "promocodes.manage", icon: "M4 4h8l8 8-8 8-8-8z M8.5 8.5h.01" },
      { id: "analytics", label: text("Аналитика", "Аналитика", "Analytics"), permission: "analytics.view", endpoint: "/staff/analytics/summary", icon: "M5 20V10 M12 20V4 M19 20v-7" },
      { id: "exports", label: text("Выгрузка отчётов", "Есептерді жүктеу", "Report export"), permission: "exports.create", endpoint: "/staff/analytics/exports", icon: "M12 4v11 M7 11l5 5 5-5 M4 20h16" },
    ],
  },
  {
    id: "system",
    label: text("Настройки", "Баптаулар", "Settings"),
    sections: [
      { id: "employees", label: text("Сотрудники", "Қызметкерлер", "Staff"), permission: "employees.manage", icon: "M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8 M5 21v-1a7 7 0 0 1 14 0v1" },
      { id: "notifications", label: text("Тексты уведомлений", "Хабарлама мәтіндері", "Notification texts"), permission: "notifications.manage", icon: "M5 18h14l-2-3V9a5 5 0 0 0-10 0v6z M10 21h4" },
      { id: "settings", label: text("Условия сервиса", "Қызмет шарттары", "Service terms"), permission: "settings.manage", endpoint: "/staff/settings", icon: "M4 7h10 M18 7h2 M16 5v4 M4 17h2 M10 17h10 M8 15v4" },
      { id: "audit", label: text("Журнал действий", "Әрекеттер журналы", "Action log"), permission: "audit.view", icon: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18 M12 7v5l3 2" },
    ],
  },
];

export const sections = sectionGroups.flatMap((group) => group.sections);
