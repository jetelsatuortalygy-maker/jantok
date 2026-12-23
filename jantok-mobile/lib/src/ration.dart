import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';
import 'app.dart';

/// Answers and the meal plan kept on this device: people put a plan together
/// before they register, and continue where they left off.
///
/// `{answers: {...}, step: 3, plan: {...}?}`
final rationProvider =
    AsyncNotifierProvider<RationController, Map<String, dynamic>?>(
      RationController.new,
    );

class RationController extends AsyncNotifier<Map<String, dynamic>?> {
  static const _key = 'ration_draft';

  @override
  Future<Map<String, dynamic>?> build() async {
    final raw = await ref.read(storageProvider).read(key: _key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(Map<String, dynamic> value) async {
    state = AsyncData(value);
    await ref.read(storageProvider).write(key: _key, value: jsonEncode(value));
  }

  Future<void> clear() async {
    state = const AsyncData(null);
    await ref.read(storageProvider).delete(key: _key);
  }
}

double _decimal(Object? value) =>
    double.tryParse('$value'.trim().replaceAll(',', '.')) ?? 0;

/// Questionnaire body the server expects, without the birth date.
Map<String, dynamic> questionnaireBody(Map<String, dynamic> answers) => {
  for (final entry in answers.entries)
    if (entry.key != 'birthDate') entry.key: entry.value,
  'preferences': <Map<String, dynamic>>[],
  'heightCm': _decimal(answers['heightCm']),
  'weightKg': _decimal(answers['weightKg']),
  'sportHoursPerWeek': _decimal(answers['sportHoursPerWeek']),
};

/// Plan for a person without an account; the server stores nothing.
Future<Map<String, dynamic>> guestPlan(
  ApiClient api,
  Map<String, dynamic> answers,
) => api.call(
  'POST',
  '/public/plan',
  authenticated: false,
  body: {...questionnaireBody(answers), 'birthDate': answers['birthDate']},
);

/// Saves the answers to the account and builds its plan.
Future<Map<String, dynamic>> accountPlan(
  ApiClient api,
  Map<String, dynamic> answers,
) async {
  final household = await api.call('GET', '/household');
  var member = (household['members'] as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .firstOrNull;
  final birthDate = '${answers['birthDate']}';
  if (member == null) {
    final profile = await api.call('GET', '/profile');
    final name = '${profile['firstName'] ?? ''}'.trim();
    member = await api.call(
      'POST',
      '/household/members',
      body: {
        'firstName': name.isEmpty ? 'JanTok' : name,
        'birthDate': birthDate,
      },
    );
  } else if ('${member['birthDate']}'.split('T').first != birthDate) {
    await api.call(
      'PATCH',
      '/household/members/${member['id']}',
      body: {'birthDate': birthDate, 'version': member['version']},
    );
  }
  await api.call(
    'PUT',
    '/household/members/${member['id']}/questionnaire',
    body: questionnaireBody(answers),
  );
  final options = await api.call('GET', '/subscriptions/options');
  return api.call(
    'POST',
    '/members/${member['id']}/recommendations',
    body: {'serviceStartDate': options['earliestStartDate']},
  );
}

/// Full years on [today] for a yyyy-MM-dd birth date.
int? ageOn(Object? birthDate, DateTime today) {
  final birth = DateTime.tryParse('$birthDate');
  if (birth == null) return null;
  final hadBirthday =
      today.month > birth.month ||
      (today.month == birth.month && today.day >= birth.day);
  return today.year - birth.year - (hadBirthday ? 0 : 1);
}
