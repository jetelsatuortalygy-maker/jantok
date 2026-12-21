import type { UiLocale } from "./navigation";

const kkMonths = ["қаңтар", "ақпан", "наурыз", "сәуір", "мамыр", "маусым", "шілде", "тамыз", "қыркүйек", "қазан", "қараша", "желтоқсан"];
const kkWeekdays: Record<string, string> = { Mon: "дс", Tue: "сс", Wed: "ср", Thu: "бс", Fri: "жм", Sat: "сн", Sun: "жс" };

/** Intl with Kazakh names: Chrome has no Kazakh locale data and prints "M12 22, Tue". */
export function formatDate(date: Date, locale: UiLocale, options: Intl.DateTimeFormatOptions) {
  if (locale !== "kk") return new Intl.DateTimeFormat(locale, options).format(date);
  const parts = new Intl.DateTimeFormat("en-GB", { ...options, ...(options.weekday ? { weekday: "short" } : {}), ...(options.month ? { month: "numeric" } : {}) }).formatToParts(date);
  const part = (type: Intl.DateTimeFormatPartTypes) => parts.find((item) => item.type === type)?.value;
  const month = part("month") && kkMonths[Number(part("month")) - 1];
  const day = [part("day") && String(Number(part("day"))), options.month === "short" ? month?.slice(0, 3) : month, part("year")].filter(Boolean).join(" ");
  const time = part("hour") && `${part("hour")}:${part("minute")}`;
  return [kkWeekdays[part("weekday") ?? ""], day, time].filter(Boolean).join(", ");
}
