export const roleLabels: Record<string, { ru: string; kk: string; en: string; hint: string }> = {
  SUPER_ADMIN: { ru: "Владелец", kk: "Иесі", en: "Owner", hint: "Все разделы, сотрудники и их пароли." },
  ADMIN: { ru: "Администратор", kk: "Әкімші", en: "Administrator", hint: "Все разделы, кроме сотрудников и журнала действий." },
  KITCHEN_MANAGER: { ru: "Шеф кухни", kk: "Ас үй басшысы", en: "Kitchen manager", hint: "Меню и план кухни." },
  KITCHEN_WORKER: { ru: "Повар", kk: "Аспаз", en: "Cook", hint: "План кухни." },
  PACKING_WORKER: { ru: "Упаковщик", kk: "Қаптаушы", en: "Packer", hint: "План кухни." },
  SUPPORT: { ru: "Поддержка", kk: "Қолдау қызметі", en: "Support", hint: "Клиенты, обращения и отзывы." },
  MARKETING: { ru: "Маркетинг", kk: "Маркетинг", en: "Marketing", hint: "Промокоды, уведомления и аналитика." },
  FINANCE: { ru: "Финансы", kk: "Қаржы", en: "Finance", hint: "Платежи, возвраты, аналитика и отчёты." },
  ANALYST: { ru: "Аналитик", kk: "Талдаушы", en: "Analyst", hint: "Аналитика и отчёты, без изменений." },
};

export const roleOrder = Object.keys(roleLabels);

export function roleName(role: { code?: string; name?: string } | undefined, locale: string) {
  const label = role?.code ? roleLabels[role.code] : undefined;
  return label ? label[locale === "kk" || locale === "en" ? locale : "ru"] : role?.name;
}
