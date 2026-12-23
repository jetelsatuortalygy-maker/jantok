import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'texts.dart';

const _site = String.fromEnvironment(
  'SITE_URL',
  defaultValue: 'https://jantok.kz',
);

/// Page of the public site in Kazakh or, for the other languages, in Russian.
Uri legalUri(String path, String language) =>
    Uri.parse('$_site${language == 'kk' ? '/kk' : ''}$path');

Future<void> openLegal(BuildContext context, String path) => launchUrl(
  legalUri(path, Localizations.localeOf(context).languageCode),
  mode: LaunchMode.externalApplication,
);

const legalPages = {
  '/offer/': UiText('Публичная оферта', 'Жария оферта', 'Public offer'),
  '/privacy/': UiText(
    'Политика конфиденциальности',
    'Құпиялық саясаты',
    'Privacy policy',
  ),
  '/consent/': UiText(
    'Согласие на обработку данных',
    'Деректерді өңдеуге келісім',
    'Consent to data processing',
  ),
  '/contacts/': UiText(
    'Контакты и реквизиты',
    'Байланыс және деректемелер',
    'Contacts and company details',
  ),
  '/delete-account/': UiText(
    'Как удалить аккаунт',
    'Аккаунтты қалай жоюға болады',
    'How to delete an account',
  ),
};
