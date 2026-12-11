import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/stage8_app.dart';

void main() {
  for (final locale in ['ru', 'kk', 'en']) {
    testWidgets(
      'bottom navigation survives nested routes and back at320 $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: JantokTheme.light(),
              locale: Locale(locale),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: MainShell(
                initialScreen: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (detailContext) => Scaffold(
                              appBar: AppBar(title: const Text('Details')),
                              body: Center(
                                child: FilledButton(
                                  onPressed: () =>
                                      Navigator.of(detailContext).pop(),
                                  child: const Text('Back'),
                                ),
                              ),
                            ),
                          ),
                        ),
                        child: const Text('Open details'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final bar = find.byKey(const ValueKey('main-nav-0'));
        final before = tester.getRect(bar);
        final icon = find.descendant(
          of: bar,
          matching: find.byType(JantokIcon),
        );
        expect(
          (tester.getCenter(icon).dx - before.center.dx).abs(),
          lessThanOrEqualTo(.5),
        );
        expect(find.byKey(const ValueKey('main-nav-4')), findsOneWidget);
        await tester.tap(find.text('Open details'));
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);
        expect(tester.getRect(bar), before);
        expect(find.byKey(const ValueKey('main-nav-4')), findsOneWidget);
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Open details'), findsOneWidget);
        expect(tester.getRect(bar), before);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
