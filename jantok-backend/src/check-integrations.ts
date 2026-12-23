import { sendAutocallCode } from './modules/auth/autocall-sms.client.js';
import { MobizonSmsClient } from './modules/auth/mobizon-sms.client.js';
import { YandexDeliveryProvider } from './modules/delivery/yandex-delivery-provider.js';
import type { DeliveryPoint } from './modules/delivery/delivery-provider.js';

/**
 * Server-side check of provider keys, without the database:
 *   node dist/check-integrations.js sms +77011234567
 *   node dist/check-integrations.js price [latitude longitude "address"]
 * "sms" sends one paid message; "price" is free and orders nothing.
 */
const [command, ...args] = process.argv.slice(2);

const say = (text: string) => process.stdout.write(`${text}\n`);

async function sms(phone = '') {
  if (!/^\+77\d{9}$/.test(phone))
    throw new Error('Укажите номер в виде +77011234567');
  if (process.env.OTP_PROVIDER_MODE === 'autocall') {
    await sendAutocallCode(phone, '123456', `check-${Date.now()}`);
    say(`СМС отправлена через AutoCall на ${phone}, код в ней 123456`);
    return;
  }
  if (!process.env.MOBIZON_API_KEY)
    throw new Error('Переменная MOBIZON_API_KEY пустая');
  const client = MobizonSmsClient.fromEnvironment();
  const { balance, currency } = await client.balance();
  say(`Mobizon: ключ принят, баланс ${balance} ${currency}`);
  const sent = await client.send(phone, 'JanTok: тестовое сообщение');
  if (sent.senderRejected)
    say('Имя отправителя не одобрено, использовано общее имя Mobizon');
  say(
    sent.awaitingModeration
      ? `СМС принята, но ждёт модерации Mobizon (кампания ${sent.campaignId})`
      : `СМС отправлена на ${phone} (сообщение ${sent.messageId})`,
  );
}

async function price(latitude?: string, longitude?: string, address?: string) {
  if (!process.env.YANDEX_DELIVERY_API_TOKEN)
    throw new Error('Переменная YANDEX_DELIVERY_API_TOKEN пустая');
  const pickup: DeliveryPoint = {
    coordinates: [
      Number(process.env.DELIVERY_PICKUP_LONGITUDE),
      Number(process.env.DELIVERY_PICKUP_LATITUDE),
    ],
    address: process.env.DELIVERY_PICKUP_ADDRESS ?? '',
  };
  const destination: DeliveryPoint = {
    coordinates: [Number(longitude ?? 71.4304), Number(latitude ?? 51.1282)],
    address: address ?? 'Астана, Байтерек',
  };
  if (
    [...pickup.coordinates!, ...destination.coordinates!].some(
      (value) => !Number.isFinite(value),
    )
  )
    throw new Error('Координаты кухни или получателя заданы неверно');
  const quote = await new YandexDeliveryProvider().calculateDelivery({
    idempotencyKey: 'check',
    orderNumber: 'check',
    rations: 1,
    recipient: { name: '', phone: '' },
    due: '',
    pickup,
    destination,
    comment: '',
  });
  say(
    `Яндекс Доставка: токен принят. ${pickup.address} → ${destination.address}: ${quote.price} ${quote.currency}` +
      (quote.distanceMeters
        ? `, ${(quote.distanceMeters / 1000).toFixed(1)} км`
        : ''),
  );
}

try {
  if (command === 'sms') await sms(args[0]);
  else if (command === 'price') await price(args[0], args[1], args[2]);
  else throw new Error('Команды: sms +7701..., price [широта долгота "адрес"]');
} catch (error) {
  process.stderr.write(
    `Ошибка: ${error instanceof Error ? error.message : 'неизвестная'}\n`,
  );
  process.exitCode = 1;
}
