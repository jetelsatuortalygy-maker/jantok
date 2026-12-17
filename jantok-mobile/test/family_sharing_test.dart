import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/family_sharing_screen.dart';

class _Api extends ApiClient {
  _Api(this.access) : super(const FlutterSecureStorage());
  final String access;
  final posts = <(String, String, Object?)>[];
  List<Map<String, dynamic>> coAdults = [];
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (path == '/household') return {'access': access, 'members': []};
    posts.add((method, path, body));
    if (path == '/household/co-adults') {
      coAdults = [
        {'id': 'c1', 'phone': '+77011234567', 'status': 'INVITED'},
      ];
    }
    return {};
  }

  @override
  Future<List<dynamic>> callList(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async => switch (path) {
    '/household/co-adults' => coAdults,
    '/household/invitations' =>
      access == 'OWNER'
          ? []
          : [
              {
                'id': 'i1',
                'invitedBy': {'firstName': 'Алия'},
              },
            ],
    _ => [],
  };
}

Widget _app(ApiClient api, Widget home) => ProviderScope(
  overrides: [legacy.apiProvider.overrideWithValue(api)],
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
    home: home,
  ),
);

void main() {
  testWidgets('owner invites the second adult by phone', (tester) async {
    final api = _Api('OWNER');
    await tester.pumpWidget(_app(api, const FamilySharingScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+7 701 123 45 67');
    await tester.tap(find.text('Пригласить'));
    await tester.pumpAndSettle();
    expect(api.posts.single.$2, '/household/co-adults');
    expect(api.posts.single.$3, {'phone': '+7 701 123 45 67'});
    expect(find.textContaining('Ждём'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('co-adult can leave and sees no invite form', (tester) async {
    final api = _Api('CO_ADULT');
    await tester.pumpWidget(_app(api, const FamilySharingScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Выйти из семьи'));
    await tester.pumpAndSettle();
    expect(api.posts.single.$2, '/household/shared/leave');
  });

  testWidgets('invited new account can join instead of onboarding', (
    tester,
  ) async {
    final api = _Api('NEW');
    var accepted = false;
    await tester.pumpWidget(
      _app(
        api,
        InvitationChoiceScreen(
          invitations: const [
            {
              'id': 'i1',
              'invitedBy': {'firstName': 'Алия'},
            },
          ],
          onAccepted: () => accepted = true,
          onOwnFamily: () {},
        ),
      ),
    );
    expect(find.text('Алия приглашает вас в семью'), findsOneWidget);
    await tester.tap(find.text('Присоединиться'));
    await tester.pumpAndSettle();
    expect(api.posts.single.$2, '/household/invitations/i1/accept');
    expect(accepted, isTrue);
  });
}
