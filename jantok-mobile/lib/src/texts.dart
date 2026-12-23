import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'api.dart';

String flowText(BuildContext context, String ru, String kk, String en) =>
    switch (Localizations.localeOf(context).languageCode) {
      'kk' => kk,
      'en' => en,
      _ => ru,
    };

/// Name of a catalog entry (allergen, diet, activity) in the app language.
String catalogText(BuildContext context, Map<String, dynamic> item) {
  final lang = Localizations.localeOf(context).languageCode;
  return '${item[lang == 'kk'
          ? 'nameKk'
          : lang == 'en'
          ? 'nameEn'
          : 'nameRu'] ?? item['nameRu'] ?? item['name'] ?? item['code'] ?? ''}';
}

/// A message kept in all three languages, so it follows a language switch.
class UiText {
  const UiText(this.ru, this.kk, this.en);
  final String ru, kk, en;
  String of(BuildContext context) => flowText(context, ru, kk, en);
}

/// Text for a person from an [UiText], an API error or a connection failure.
/// Call it while building: screens keep the error itself, not its text.
String flowError(BuildContext context, Object e) {
  if (e is UiText) return e.of(context);
  if (e is TimeoutException) {
    return flowText(
      context,
      'Сервер не ответил. Проверьте соединение и повторите.',
      'Сервер жауап бермеді. Байланысты тексеріп, қайталаңыз.',
      'The server did not respond. Check your connection and retry.',
    );
  }
  if (e is ApiException) {
    switch (e.code) {
      case 'OFFLINE':
      case 'NETWORK_UNAVAILABLE':
      case 'NETWORK_ERROR':
      case 'SERVICE_UNAVAILABLE':
      case 'INVALID_RESPONSE':
        return flowText(
          context,
          'Не удалось подключиться. Проверьте соединение и повторите.',
          'Желіге қосылмады. Байланысты тексеріп, қайталаңыз.',
          'Could not connect. Check your connection and retry.',
        );
      case 'OTP_INVALID':
      case 'INVALID_OTP':
      case 'OTP_INVALID_OR_EXPIRED':
        return flowText(
          context,
          'Неверный или устаревший код. Запросите новый.',
          'Код қате немесе ескірген. Жаңасын сұраңыз.',
          'Invalid or expired code. Request a new one.',
        );
      case 'INVALID_PHONE':
      case 'PHONE_COUNTRY_NOT_SUPPORTED':
        return flowText(
          context,
          'Нужен казахстанский мобильный номер, например +77001234567.',
          'Қазақстандық ұялы нөмір керек, мысалы +77001234567.',
          'Enter a Kazakhstan mobile number, for example +77001234567.',
        );
      case 'OTP_PROVIDER_NOT_CONFIGURED':
        return flowText(
          context,
          'Регистрация по СМС пока не работает. Напишите нам, мы поможем.',
          'СМС арқылы тіркелу әзірге жұмыс істемейді. Бізге жазыңыз, көмектесеміз.',
          'SMS sign-up is not available yet. Write to us and we will help.',
        );
      case 'SMS_SEND_FAILED':
        return flowText(
          context,
          'Не получилось отправить СМС. Попробуйте ещё раз через минуту.',
          'СМС жіберілмеді. Бір минуттан кейін қайталап көріңіз.',
          'We could not send the SMS. Try again in a minute.',
        );
      case 'OTP_RATE_LIMITED':
        return flowText(
          context,
          'Слишком много запросов кода. Попробуйте через час.',
          'Код тым көп сұралды. Бір сағаттан кейін қайталаңыз.',
          'Too many code requests. Try again in an hour.',
        );
      case 'OTP_RESEND_DELAY':
        return flowText(
          context,
          'Немного подождите перед повторной отправкой кода.',
          'Кодты қайта сұрамас бұрын сәл күтіңіз.',
          'Wait a moment before requesting another code.',
        );
      case 'MEMBER_VERSION_CONFLICT':
      case 'PLAN_STALE':
      case 'PROFILE_CHANGED':
        return flowText(
          context,
          'Данные изменились. Обновите анкету и соберите рацион заново.',
          'Деректер өзгерді. Сауалнаманы жаңартып, рационды қайта құрастырыңыз.',
          'Your information changed. Refresh the profile and rebuild the plan.',
        );
      case 'SUBSCRIBED_MEMBER_CHANGE':
        return flowText(
          context,
          'У вас есть подписка, поэтому дату рождения меняет поддержка. Напишите нам.',
          'Жазылымыңыз бар, сондықтан туған күнді қолдау қызметі өзгертеді. Бізге жазыңыз.',
          'You have a subscription, so support changes the birth date. Please write to us.',
        );
      case 'NO_SAFE_MEAL':
      case 'NO_SAFE_MEAL_FOR_SLOT':
      case 'MENU_NOT_PUBLISHED':
      case 'INCOMPLETE_MENU':
      case 'MENU_INCOMPLETE':
        return flowText(
          context,
          'Для всех приёмов пищи пока не хватает подходящих блюд. Мы сохранили ограничения — подберите другой период или обратитесь в поддержку.',
          'Барлық ас уақытына сай тағамдар жеткіліксіз. Шектеулер сақталды. Басқа кезеңді таңдаңыз немесе қолдауға жазыңыз.',
          'There are not enough suitable dishes for every meal. Your restrictions are saved. Choose another period or contact support.',
        );
      case 'PREFERENCES_CONFIRMATION_REQUIRED':
        return flowText(
          context,
          'В рационе есть нелюбимые продукты. Проверьте состав и подтвердите вариант.',
          'Мәзірде ұнамайтын өнімдер бар. Құрамын тексеріп, нұсқаны растаңыз.',
          'The plan includes foods you dislike. Review the ingredients and confirm this option.',
        );
      case 'UNSAFE_ADDON':
      case 'UNSAFE_MEAL_SELECTION':
        return flowText(
          context,
          'Этот продукт не подходит по текущим ограничениям. Выберите другой вариант.',
          'Бұл өнім қазіргі шектеулерге сай емес. Басқа нұсқаны таңдаңыз.',
          'This item does not meet the current restrictions. Choose another option.',
        );
      case 'INVALID_CREDENTIALS':
        return flowText(
          context,
          'Проверьте номер телефона и пароль.',
          'Телефон нөмірі мен құпиясөзді тексеріңіз.',
          'Check your phone number and password.',
        );
      case 'FILE_TOO_LARGE':
      case 'ATTACHMENT_REQUIRED':
      case 'ATTACHMENT_INVALID':
        return flowText(
          context,
          'Подойдёт фото JPEG, PNG или WebP до 5 МБ.',
          'JPEG, PNG немесе WebP форматындағы, 5 МБ-қа дейінгі фото жарайды.',
          'Use a JPEG, PNG or WebP photo up to 5 MB.',
        );
      case 'ALLERGY_REVIEW_REQUIRED':
        return flowText(
          context,
          'Ограничение требует проверки. Мы сохранили его для специалиста.',
          'Шектеуді маман тексеруі керек. Деректер сақталды.',
          'This restriction needs review. Your information has been saved.',
        );
    }
    return flowText(
      context,
      'Не удалось выполнить действие. Проверьте данные и повторите.',
      'Әрекет орындалмады. Деректерді тексеріп, қайталаңыз.',
      'Could not complete this action. Check your details and retry.',
    );
  }
  return flowText(
    context,
    'Не удалось выполнить действие. Проверьте соединение и повторите.',
    'Әрекет орындалмады. Байланысты тексеріп, қайталаңыз.',
    'Could not complete this action. Check your connection and retry.',
  );
}

/// Date in the app language, by default without the year.
String shortDate(BuildContext context, Object? value, [String? pattern]) {
  final date = DateTime.tryParse('$value');
  if (date == null) return '—';
  return DateFormat(
    pattern ?? 'd MMMM',
    Localizations.localeOf(context).languageCode,
  ).format(date);
}

/// Today in Astana as yyyy-MM-dd: service dates are local to the kitchen.
String astanaToday() =>
    DateFormat('yyyy-MM-dd')
        .format(DateTime.now().toUtc().add(const Duration(hours: 5)));

/// When the food for [serviceDate] arrives. It always comes the evening
/// before, so people see "today", "tomorrow" or the date of that evening.
String deliveryEvening(BuildContext context, String serviceDate) {
  final service = DateTime.tryParse(serviceDate);
  if (service == null) return '—';
  final arrives = service.subtract(const Duration(days: 1));
  final days = arrives.difference(DateTime.parse(astanaToday())).inDays;
  if (days == 0) {
    return flowText(context, 'сегодня вечером', 'бүгін кешке', 'this evening');
  }
  if (days == 1) {
    return flowText(
      context,
      'завтра вечером',
      'ертең кешке',
      'tomorrow evening',
    );
  }
  final day = shortDate(context, arrives.toIso8601String());
  return flowText(
    context,
    '$day вечером',
    '$day күні кешке',
    'on the evening of $day',
  );
}
