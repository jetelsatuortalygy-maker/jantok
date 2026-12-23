import { normalizeCustomerPhone } from './common/phone.js';
import { PrismaService } from './database/prisma.service.js';
import {
  revokeStaffPassword,
  setStaffPassword,
  staffPasswordProblem,
} from './modules/auth/staff-access.js';

/**
 * Admin panel passwords, run on the server. The password is read from stdin so
 * that it stays out of the process list and the shell history:
 *   node dist/staff-password.js admin +77011234567 "Имя Фамилия"  password and all rights
 *   node dist/staff-password.js set +77011234567 "Имя Фамилия"    password, same roles
 *   node dist/staff-password.js check +77011234567   test the password only
 *   node dist/staff-password.js phone 87011234567    print the phone as +7…
 *   node dist/staff-password.js revoke +77011234567  close access
 *   node dist/staff-password.js admins               phones with all rights
 */
const [command, rawPhone = '', name] = process.argv.slice(2);

const say = (text: string) => process.stdout.write(`${text}\n`);

function phoneArgument() {
  try {
    return normalizeCustomerPhone(rawPhone);
  } catch {
    throw new Error('Нужен казахстанский номер вида +77011234567.');
  }
}

async function passwordFromStdin(phone: string) {
  let input = '';
  for await (const chunk of process.stdin.setEncoding('utf8')) input += chunk;
  const password = input.replace(/\r?\n$/, '');
  const problem = staffPasswordProblem(password, phone);
  if (problem) throw new Error(problem);
  return password;
}

async function withDatabase(action: (prisma: PrismaService) => Promise<void>) {
  const prisma = new PrismaService();
  try {
    await action(prisma);
  } finally {
    await prisma.$disconnect();
  }
}

async function run() {
  if (command === 'phone') return say(phoneArgument());
  if (command === 'check') {
    await passwordFromStdin(phoneArgument());
    return;
  }
  if (command === 'admin' || command === 'set') {
    const phone = phoneArgument();
    const password = await passwordFromStdin(phone);
    return withDatabase(async (prisma) => {
      await setStaffPassword(prisma, phone, password, {
        name,
        roleCode: command === 'admin' ? 'SUPER_ADMIN' : undefined,
      });
      say(`Пароль для ${phone} сохранён.`);
    });
  }
  if (command === 'revoke') {
    const phone = phoneArgument();
    return withDatabase(async (prisma) => {
      say(
        (await revokeStaffPassword(prisma, phone))
          ? `Доступ для ${phone} закрыт.`
          : `У ${phone} доступа не было.`,
      );
    });
  }
  if (command === 'admins')
    return withDatabase(async (prisma) => {
      const admins = await prisma.employee.findMany({
        where: {
          status: 'ACTIVE',
          credential: { isNot: null },
          roles: { some: { role: { code: 'SUPER_ADMIN' } } },
        },
        select: { phone: true },
        orderBy: { createdAt: 'asc' },
      });
      for (const admin of admins) say(admin.phone);
    });
  throw new Error('Команды: admin, set, check, phone, revoke, admins');
}

await run().catch((error: Error) => {
  process.stderr.write(`${error.message}\n`);
  process.exitCode = 1;
});
