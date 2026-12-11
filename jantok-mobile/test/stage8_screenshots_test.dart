import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:jantok/l10n/app_localizations.dart';
import 'package:jantok/src/api.dart';
import 'package:jantok/src/addresses_screen.dart';
import 'package:jantok/src/app.dart' as legacy;
import 'package:jantok/src/design_system.dart';
import 'package:jantok/src/stage8_app.dart';
import 'package:jantok/src/meal_plan_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> loadAppFonts() async {
    final manifest = jsonDecode(
      await rootBundle.loadString('FontManifest.json'),
    ) as List<dynamic>;
    for (final raw in manifest) {
      final entry = raw as Map<String, dynamic>;
      final loader = FontLoader(entry['family'] as String);
      for (final font in entry['fonts'] as List<dynamic>) {
        loader.addFont(
          rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
        );
      }
      await loader.load();
    }
  }

  setUpAll(loadAppFonts);

  Future<void> capture(
    WidgetTester tester,
    String name,
    Widget screen, {
    Locale locale = const Locale('kk'),
    ApiClient? apiClient,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          legacy.apiProvider.overrideWithValue(apiClient ?? FixtureApiClient()),
        ],
        child: RepaintBoundary(
          key: const ValueKey('capture'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: JantokTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: screen,
          ),
        ),
      ),
    );
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final scene in ['welcome', 'measure', 'family']) {
        await precacheImage(AssetImage('assets/mascot/$scene.png'), context);
      }
    });
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (const bool.fromEnvironment('WRITE_DESIGN_PREVIEWS')) {
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture')),
        );
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('output/demo-previews').create(recursive: true);
        await File('output/demo-previews/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      await tester.binding.setSurfaceSize(null);
      return;
    }
    await expectLater(
      find.byKey(const ValueKey('capture')),
      matchesGoldenFile('../output/stage8/$name.png'),
    );
    await tester.binding.setSurfaceSize(null);
  }

  testWidgets('family questionnaire screenshot', (tester) async {
    await capture(
      tester,
      'family_questionnaire',
      const QuestionnaireStage8Screen(
        memberId: 'member-1',
        memberName: 'Аружан',
      ),
    );
  });

  testWidgets('home screenshot', (tester) async {
    await capture(tester, 'home', const Scaffold(body: HomeScreen()));
  });

  testWidgets('main shell screenshot', (tester) async {
    await capture(tester, 'shell_home', const MainShell());
  });

  testWidgets('menu member switch screenshot', (tester) async {
    await capture(
      tester,
      'menu_member_switch',
      const Scaffold(body: MenuScreen()),
    );
  });

  testWidgets('meal details allergy screenshot', (tester) async {
    await capture(
      tester,
      'meal_details_allergy',
      PersonalizedMealDetailsScreen(
        option: FixtureApiClient.option,
        member:
            (FixtureApiClient.household['members'] as List).first
                as Map<String, dynamic>,
        serviceDate: '2026-11-07',
      ),
    );
  });

  testWidgets('subscription calendar screenshot', (tester) async {
    await capture(tester, 'subscription_calendar', const SubscriptionScreen());
  });

  testWidgets('delivery tracking screenshot', (tester) async {
    await capture(
      tester,
      'delivery_tracking',
      const Scaffold(body: DeliveryScreen()),
    );
  });

  testWidgets('club screenshot', (tester) async {
    await capture(tester, 'club', const Scaffold(body: ClubDashboardScreen()));
  });

  testWidgets('profile screenshot', (tester) async {
    await capture(tester, 'profile', const Scaffold(body: ProfileScreen()));
  });

  testWidgets('checkout screenshot', (tester) async {
    await capture(tester, 'checkout', const CheckoutScreen());
  });

  testWidgets('address book screenshot', (tester) async {
    await capture(
      tester,
      'address_book',
      AddressBookScreen(onTabRequested: (_) {}),
      locale: const Locale('ru'),
      apiClient: AddressFixtureApiClient(),
    );
  });

  testWidgets('address editor saves the existing address version', (
    tester,
  ) async {
    final api = RecordingAddressApiClient();
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [legacy.apiProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: JantokTheme.light(),
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const AddressEditScreen(
            address: {
              'id': 'address-1',
              'label': 'Дом',
              'streetAddress': 'ул. Кабанбай батыра, 15',
              'latitude': '51.1282',
              'longitude': '71.4304',
              'version': 0,
              'isDefault': true,
            },
            config: {
              'zoneMode': 'DEMO',
              'sampleAddresses': [
                {'latitude': 51.2, 'longitude': 71.5},
              ],
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(1),
      'ул. Кабанбай батыра, 17',
    );
    await tester.pump();
    expect(find.widgetWithText(TextField, 'Широта'), findsNothing);
    expect(find.widgetWithText(TextField, 'Долгота'), findsNothing);
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(api.lastMethod, 'PATCH');
    expect(api.lastPath, '/household/addresses/address-1');
    expect(api.lastBody?['version'], 0);
    expect(api.lastBody?['latitude'], 51.1282);
    expect(api.lastBody?['longitude'], 71.4304);
    expect(api.lastBody?['streetAddress'], 'ул. Кабанбай батыра, 17');
    await tester.binding.setSurfaceSize(null);
  });
}

class FixtureApiClient extends ApiClient {
  FixtureApiClient() : super(const FlutterSecureStorage());

  static final meal = <String, dynamic>{
    'id': 'meal-1',
    'code': 'CHICKEN_BOWL',
    'caloriesKcal': 540,
    'servingWeightGrams': 420,
    'proteinGrams': 40,
    'fatGrams': 16,
    'carbGrams': 58,
    'translations': [
      {
        'locale': 'kk',
        'name': 'Көкөністі тауық боулы',
        'description': 'Теңгерімді түскі ас',
      },
      {'locale': 'ru', 'name': 'Боул с курицей и овощами'},
      {'locale': 'en', 'name': 'Chicken vegetable bowl'},
    ],
    'ingredients': [
      {
        'ingredientId': 'chicken',
        'ingredient': {
          'id': 'chicken',
          'code': 'CHICKEN',
          'nameRu': 'Курица',
          'nameKk': 'Тауық',
          'nameEn': 'Chicken',
          'allergens': [],
        },
      },
      {
        'ingredientId': 'rice',
        'ingredient': {
          'id': 'rice',
          'code': 'RICE',
          'nameRu': 'Рис',
          'nameKk': 'Күріш',
          'nameEn': 'Rice',
          'allergens': [],
        },
      },
      {
        'ingredientId': 'sesame',
        'ingredient': {
          'id': 'sesame',
          'code': 'SESAME',
          'nameRu': 'Кунжут',
          'nameKk': 'Күнжіт',
          'nameEn': 'Sesame',
          'allergens': [
            {
              'allergen': {
                'id': 'sesame',
                'nameRu': 'Кунжут',
                'nameKk': 'Күнжіт',
                'nameEn': 'Sesame',
              },
            },
          ],
        },
      },
    ],
    'allergenRisks': [
      {
        'allergen': {
          'id': 'sesame',
          'code': 'SESAME',
          'nameRu': 'Кунжут',
          'nameKk': 'Күнжіт',
          'nameEn': 'Sesame',
        },
      },
    ],
    'reviews': [
      {'rating': 5, 'comment': 'Дәмді әрі тойымды'},
      {'rating': 4, 'comment': 'Свежие овощи'},
    ],
  };

  static final option = <String, dynamic>{
    'id': 'option-1',
    'mealType': 'LUNCH',
    'mealId': 'meal-1',
    'meal': meal,
    'memberSafety': [
      {
        'memberId': 'member-1',
        'safe': false,
        'reasons': ['MEAL_ALLERGEN_CONTAINS:SESAME'],
      },
      {'memberId': 'member-2', 'safe': true, 'reasons': <String>[]},
    ],
  };
  static final safeMeal = <String, dynamic>{
    ...meal,
    'id': 'meal-safe',
    'code': 'CHICKEN_SAFE',
    'ingredients': (meal['ingredients'] as List).take(2).toList(),
    'allergenRisks': <dynamic>[],
    'translations': [
      {
        'locale': 'kk',
        'name': 'Тауық және күріш',
        'description': 'Көкөніс пен күріш қосылған піскен тауық',
      },
      {
        'locale': 'ru',
        'name': 'Курица с рисом',
        'description': 'Запечённая курица с рисом и овощами',
      },
      {
        'locale': 'en',
        'name': 'Chicken with rice',
        'description': 'Roast chicken with rice and vegetables',
      },
    ],
  };
  static final nutrition = {
    'weightGrams': 420,
    'caloriesKcal': 540,
    'proteinGrams': 40,
    'fatGrams': 16,
    'carbGrams': 58,
  };
  static final menuOptions = [
    for (final type in ['BREAKFAST', 'LUNCH', 'DINNER']) ...[
      {...option, 'id': 'unsafe-$type', 'mealType': type},
      {
        'id': 'safe-$type',
        'mealType': type,
        'mealId': 'meal-safe',
        'meal': {
          ...safeMeal,
          'portions': [
            {'code': 'STANDARD', 'nutrition': nutrition},
          ],
        },
        'memberSafety': [
          {'memberId': 'member-1', 'safe': true, 'reasons': <String>[]},
          {'memberId': 'member-2', 'safe': true, 'reasons': <String>[]},
        ],
      },
    ],
  ];

  static final household = <String, dynamic>{
    'id': 'household-1',
    'onboardingStep': 'COMPLETED',
    'members': [
      {
        'id': 'member-1',
        'firstName': 'Аружан',
        'birthDate': '1991-05-12T00:00:00.000Z',
        'profile': {
          'questionnaireCompletedAt': '2026-11-05',
          'heightCm': 165,
          'weightKg': 60,
          'goal': 'MAINTAIN',
          'activityLevelId': 'activity-1',
          'dietTypeId': 'diet-1',
          'allergyDeclarationStatus': 'DECLARED',
          'portionPreference': 'STANDARD',
        },
        'allergies': [
          {'allergenId': 'allergen-1'},
        ],
        'foodPreferences': <dynamic>[],
      },
      {
        'id': 'member-2',
        'firstName': 'Алихан',
        'birthDate': '2017-02-03T00:00:00.000Z',
        'profile': {
          'questionnaireCompletedAt': '2026-11-05',
          'heightCm': 135,
          'weightKg': 30,
          'goal': 'MAINTAIN',
          'activityLevelId': 'activity-1',
          'dietTypeId': 'diet-1',
          'allergyDeclarationStatus': 'NONE',
          'portionPreference': 'SMALL',
        },
        'allergies': <dynamic>[],
        'foodPreferences': <dynamic>[],
      },
    ],
    'addresses': [
      {
        'id': 'address-1',
        'label': 'Үй',
        'streetAddress': 'Қабанбай батыр, 15',
        'deliverySlotId': 'slot-1',
        'isDefault': true,
      },
    ],
  };

  static final subscription = <String, dynamic>{
    'id': 'subscription-1',
    'status': 'ACTIVE',
    'startDate': '2026-11-06T00:00:00.000Z',
    'currentEndDate': '2026-12-05T00:00:00.000Z',
    'summary': {
      'paidDays': 30,
      'deliveredDays': 1,
      'remainingDays': 29,
      'nextServiceDate': '2026-11-07',
    },
    'autoRenew': true,
    'serviceDays': List.generate(30, (index) {
      final date = DateTime(2026, 11, 6).add(Duration(days: index));
      return {
        'id': 'day-$index',
        'serviceDate': date.toIso8601String(),
        'status': index == 0 ? 'DELIVERED' : 'PLANNED',
        if (index == 1)
          'dailyFulfillment': {
            'id': 'delivery-1',
            'status': 'OUT_FOR_DELIVERY',
          },
      };
    }),
  };

  @override
  Future<Object?> callObject(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
    bool retryAuthentication = true,
  }) => call(method, path, body: body, authenticated: authenticated);

  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (path == '/household') return household;
    if (path == '/household/onboarding-draft') {
      return {'version': 0, 'payload': <String, dynamic>{}};
    }
    if (path == '/deliveries/config') {
      return {
        'maxSavedAddresses': 5,
        'zoneMode': 'DEMO',
        'slots': [
          {
            'id': 'slot-1',
            'name': '07:00–09:00',
            'startMinutes': 420,
            'endMinutes': 540,
          },
        ],
      };
    }
    if (path == '/subscriptions/current') return subscription;
    if (path == '/subscriptions/options') {
      return {
        'earliestStartDate': '2026-11-07',
        'serviceDayCount': 30,
        'pricePerMemberKzt': 70000,
      };
    }
    if (path.startsWith('/menu')) {
      return {
        'days': List.generate(7, (index) {
          final date = DateTime(2026, 11, 7).add(Duration(days: index));
          return {
            'serviceDate': date.toIso8601String().split('T').first,
            'serviceDayStatus': 'PLANNED',
            'options': menuOptions,
            'selections': [
              for (final memberId in ['member-1', 'member-2'])
                for (final type in ['BREAKFAST', 'LUNCH', 'DINNER'])
                  {
                    'memberId': memberId,
                    'mealId': memberId == 'member-1' ? 'meal-safe' : 'meal-1',
                    'mealType': type,
                    'status': 'SAFE',
                    'meal': memberId == 'member-1' ? safeMeal : meal,
                    'nutritionSnapshot': nutrition,
                    'recipeSnapshot': {'portion': 'STANDARD'},
                  },
            ],
          };
        }),
      };
    }
    if (path == '/loyalty/club') {
      return {
        'wallet': {'availableKzt': 18400, 'reservedKzt': 1200},
        'membership': {
          'qualifyingPaidCycles': 5,
          'tier': {'nameRu': 'Silver'},
        },
        'nextTier': {'thresholdPaidCycles': 6},
        'referralCode': 'ARUZHAN24',
        'invitedFriends': [
          {'displayName': 'Д.', 'status': 'QUALIFIED'},
          {'displayName': 'М.', 'status': 'REGISTERED'},
        ],
      };
    }
    if (path.contains('/tracking')) {
      return {
        'status': 'ON_THE_WAY',
        'slot': '07:00–09:00',
        'financialStatus': 'PAID',
        'courier': {'phone': '+77000000000'},
        'tracking': {'latitude': 51.1282, 'longitude': 71.4304},
        'eta': {'eta': '08:12'},
      };
    }
    if (path == '/catalogs/questionnaire') {
      return {
        'activityLevels': [
          {
            'id': 'activity-1',
            'nameKk': 'Орташа белсенділік',
            'nameRu': 'Средняя активность',
            'nameEn': 'Moderate activity',
          },
        ],
        'dietTypes': [
          {
            'id': 'diet-1',
            'nameKk': 'Теңгерімді',
            'nameRu': 'Сбалансированное',
            'nameEn': 'Balanced',
          },
        ],
        'allergens': [
          {
            'id': 'allergen-1',
            'nameKk': 'Күнжіт',
            'nameRu': 'Кунжут',
            'nameEn': 'Sesame',
          },
        ],
        'sportTypes': [
          {'id': 'sport-1', 'nameRu': 'Бег'},
        ],
        'ingredients': [
          {'id': 'ingredient-1', 'nameRu': 'Лук'},
        ],
      };
    }
    if (path == '/support/notification-preferences') {
      return {
        'servicePushEnabled': true,
        'marketingPushEnabled': false,
        'locale': 'kk',
      };
    }
    return <String, dynamic>{};
  }

  @override
  Future<List<dynamic>> callList(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async => <dynamic>[];
}

class AddressFixtureApiClient extends FixtureApiClient {
  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (path == '/household') {
      return {
        'addresses': [
          {
            'id': 'address-1',
            'label': 'Дом',
            'streetAddress': 'ул. Кабанбай батыра, 15',
            'apartment': '42',
            'entrance': '2',
            'floor': '5',
            'intercom': '42К',
            'landmarks': 'у аптеки',
            'isDefault': true,
            'version': 0,
            'latitude': '51.1282',
            'longitude': '71.4304',
          },
          {
            'id': 'address-2',
            'label': 'Офис',
            'streetAddress': 'пр. Тұран, 20',
            'apartment': '305',
            'entrance': '1',
            'floor': '3',
            'landmarks': 'бизнес-центр',
            'isDefault': false,
            'version': 0,
            'latitude': '51.1282',
            'longitude': '71.4304',
          },
          {
            'id': 'address-3',
            'label': 'Родители',
            'streetAddress': 'ул. Сарайшык, 7',
            'apartment': '18',
            'entrance': '3',
            'floor': '9',
            'landmarks': 'у школы',
            'isDefault': false,
            'version': 0,
            'latitude': '51.1282',
            'longitude': '71.4304',
          },
        ],
      };
    }
    return super.call(method, path, body: body, authenticated: authenticated);
  }
}

class RecordingAddressApiClient extends AddressFixtureApiClient {
  String? lastMethod;
  String? lastPath;
  Map<String, dynamic>? lastBody;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    if (method == 'PATCH' && path.startsWith('/household/addresses/')) {
      lastMethod = method;
      lastPath = path;
      lastBody = body as Map<String, dynamic>;
      return lastBody!;
    }
    return super.call(method, path, body: body, authenticated: authenticated);
  }
}
