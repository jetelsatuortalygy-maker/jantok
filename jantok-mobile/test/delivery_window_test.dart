import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations_ru.dart';
import 'package:jantok/src/stage8_app.dart';

void main() {
  final l = AppLocalizationsRu();

  test('evening-before slot is labelled with the previous evening', () {
    expect(
      deliveryWindowLabel({'startMinutes': -360, 'endMinutes': -240}, l),
      'накануне 18:00–20:00',
    );
  });

  test('same-day slot keeps the plain time range', () {
    expect(
      deliveryWindowLabel({'startMinutes': 360, 'endMinutes': 480}, l),
      '06:00–08:00',
    );
  });

  test('unknown slot shape falls back to text', () {
    expect(deliveryWindowLabel('EVENING', l), 'EVENING');
    expect(deliveryWindowLabel(null, l), '');
  });
}
