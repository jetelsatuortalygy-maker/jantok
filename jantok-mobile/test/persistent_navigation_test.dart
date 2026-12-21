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
        tester.view
          ..physicalSize = const Size(320, 720)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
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
        expect(find.byKey(const ValueKey('main-nav-3')), findsOneWidget);
        await tester.tap(find.text('Open details'));
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);
        expect(tester.getRect(bar), before);
        expect(find.byKey(const ValueKey('main-nav-3')), findsOneWidget);
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Open details'), findsOneWidget);
        expect(tester.getRect(bar), before);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (width, side) in [(820.0, 104.0), (1440.0, 248.0)]) {
    testWidgets('navigation moves to the left side at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late Size page;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: JantokTheme.light(),
            locale: const Locale('ru'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: MainShell(
              initialScreen: Builder(
                builder: (context) {
                  page = MediaQuery.sizeOf(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final items = [
        for (var i = 0; i < 4; i++)
          tester.getRect(find.byKey(ValueKey('main-nav-$i'))),
      ];
      expect(page.width, width - side);
      for (final (index, item) in items.indexed) {
        expect(item.right, lessThanOrEqualTo(side));
        if (index > 0) expect(item.top, greaterThan(items[index - 1].bottom));
      }
      // Screen readers must still reach the side bar next to the page route.
      expect(
        find.semantics.byPredicate((node) => node.label.contains('Доставка')),
        findsOne,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
