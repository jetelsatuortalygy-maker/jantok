"use client";

import { FormEvent, useState } from "react";
import styles from "./page.module.css";
import { roleLabels, roleOrder } from "./roles";

type Props = {
  employee: Record<string, unknown>;
  isSelf: boolean;
  call: (path: string, init?: RequestInit) => Promise<unknown>;
  onSaved: () => Promise<void>;
  onCreated: () => void;
  onOwnPasswordChanged: () => void;
  onMessage: (message: string) => void;
};

const errorText: Record<string, string> = {
  EMPLOYEE_EXISTS: "Сотрудник с этим номером уже есть в списке. Откройте его карточку.",
  INVALID_PHONE: "Проверьте номер телефона.",
  PHONE_COUNTRY_NOT_SUPPORTED: "Нужен казахстанский номер.",
  LAST_SUPER_ADMIN_PROTECTED: "Это последний владелец с доступом. Сначала назначьте другого.",
  OWN_ACCESS_PROTECTED: "Свою роль и доступ изменить нельзя.",
};

/** Four groups without look-alike characters: easy to dictate, hard to guess. */
function newPassword() {
  const letters = "abcdefghkmnpqrstuvwxyz";
  const digits = "23456789";
  const values = crypto.getRandomValues(new Uint32Array(16));
  const pick = (set: string, index: number) => set[values[index] % set.length];
  return [0, 4, 8, 12].map((start) => pick(letters, start) + pick(letters, start + 1) + pick(digits, start + 2) + pick(digits, start + 3)).join("-");
}

export function EmployeeEditor({ employee, isSelf, call, onSaved, onCreated, onOwnPasswordChanged, onMessage }: Props) {
  const creating = employee.id === "new";
  const user = employee.user as { firstName?: string; lastName?: string } | null | undefined;
  const roles = (employee.roles as Array<{ role: { code: string } }> | undefined) ?? [];
  const suspended = employee.status === "SUSPENDED";
  const hasPassword = Boolean(employee.credential);
  const [phone, setPhone] = useState("");
  const [name, setName] = useState([user?.firstName, user?.lastName].filter(Boolean).join(" "));
  const [role, setRole] = useState(roles[0]?.role.code ?? "");
  const [password, setPassword] = useState("");
  const [saving, setSaving] = useState(false);

  async function send(body: Record<string, unknown>, done: string) {
    setSaving(true);
    try {
      await call(creating ? "/staff/employees" : `/staff/employees/${employee.id}`, { method: creating ? "POST" : "PATCH", body: JSON.stringify(body) });
      if (isSelf && body.password) { onOwnPasswordChanged(); return; }
      setPassword("");
      await onSaved();
      if (creating) onCreated();
      onMessage(done);
    } catch (error) {
      const code = (error as { code?: string }).code ?? "";
      onMessage(errorText[code] ?? (code === "STAFF_PASSWORD_WEAK" ? `Пароль не подходит. ${(error as Error).message}` : "Не удалось сохранить. Проверьте поля и попробуйте ещё раз."));
    } finally { setSaving(false); }
  }
  function save(event: FormEvent) {
    event.preventDefault();
    void send(
      { ...(creating ? { phone } : {}), ...(name.trim() ? { name: name.trim() } : {}), ...(isSelf ? {} : { roleCode: role }), ...(password ? { password } : {}) },
      creating ? "Сотрудник добавлен. Передайте ему номер и пароль для входа." : password ? "Сохранено. Со старым паролем войти уже нельзя." : "Сохранено.",
    );
  }

  return <form className={styles.promoEditor} onSubmit={save} autoComplete="off">
    <h3>{creating ? "Кто и с какими правами" : "Данные и доступ"}</h3>
    {creating && <label>Телефон<input type="tel" value={phone} onChange={(event) => setPhone(event.target.value)} placeholder="+7 701 123 45 67" required /></label>}
    <label>Имя и фамилия<input value={name} onChange={(event) => setName(event.target.value)} minLength={2} maxLength={120} required={creating} /></label>
    {!isSelf && <label>Роль<select value={role} onChange={(event) => setRole(event.target.value)} required>
      <option value="" disabled>Выберите роль</option>
      {roleOrder.map((code) => <option key={code} value={code}>{roleLabels[code].ru}</option>)}
    </select></label>}
    {role && !isSelf && <p>{roleLabels[role]?.hint}</p>}
    <label>{creating ? "Пароль" : hasPassword ? "Новый пароль" : "Пароль, пока не задан"}<input value={password} onChange={(event) => setPassword(event.target.value)} minLength={10} maxLength={128} placeholder={creating || !hasPassword ? "" : "Оставьте пустым, чтобы не менять"} autoComplete="off" spellCheck={false} required={creating} /></label>
    <button type="button" className={styles.secondary} onClick={() => setPassword(newPassword())}>Придумать пароль</button>
    <p>От 10 символов, буквы и цифры. Сохраните его сейчас: потом посмотреть пароль нельзя, только задать новый.{isSelf && " После смены своего пароля нужно войти заново."}</p>
    <button type="submit" disabled={saving}>{creating ? "Добавить сотрудника" : "Сохранить"}</button>
    {!creating && !isSelf && <button type="button" className={styles.secondary} disabled={saving} onClick={() => void send({ status: suspended ? "ACTIVE" : "SUSPENDED" }, suspended ? "Доступ открыт." : "Доступ закрыт, сотрудник вышел из админки.")}>{suspended ? "Открыть доступ" : "Закрыть доступ"}</button>}
  </form>;
}
