import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:jantok/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'app.dart' as legacy;
import 'addresses_screen.dart';
import 'design_system.dart';
import 'onboarding_flow.dart';
import 'commerce_screens.dart';
import 'meal_plan_screens.dart';
import 'family_sharing_screen.dart';

final localeProvider = AsyncNotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);
final onboardingProvider = AsyncNotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);

/// Support WhatsApp number (digits only) from the public runtime config.
final supportWhatsappProvider = FutureProvider<String?>((ref) async {
  try {
    final config = await ref
        .read(legacy.apiProvider)
        .call('GET', '/config/runtime', authenticated: false);
    final effective = config['effective'];
    final support = effective is Map ? effective['support'] : null;
    final phone = support is Map ? support['whatsappPhone'] : null;
    return phone is String && phone.isNotEmpty ? phone : null;
  } catch (_) {
    return null;
  }
});

Future<void> openWhatsappSupport(String phone) => launchUrl(
  Uri.https('wa.me', '/$phone'),
  mode: LaunchMode.externalApplication,
);

/// Slot minutes are relative to the service date; negative means the
/// evening before (the whole next-day ration arrives the evening before).
String deliveryWindowLabel(Object? rawSlot, AppLocalizations l) {
  if (rawSlot is! Map) return '${rawSlot ?? ''}';
  final start = rawSlot['startMinutes'];
  final end = rawSlot['endMinutes'];
  if (start is! num || end is! num) return '${rawSlot['code'] ?? ''}';
  String clock(num minutes) {
    final local = ((minutes.toInt() % 1440) + 1440) % 1440;
    return '${(local ~/ 60).toString().padLeft(2, '0')}:${(local % 60).toString().padLeft(2, '0')}';
  }

  final range = '${clock(start)}–${clock(end)}';
  return start < 0 ? '${l.deliveryDayBefore} $range' : range;
}

class LocaleController extends AsyncNotifier<Locale> {
  @override
  Future<Locale> build() async {
    final code = await ref.read(legacy.storageProvider).read(key: 'locale');
    return Locale(code == 'ru' || code == 'en' ? code! : 'kk');
  }

  Future<void> select(String code) async {
    await ref.read(legacy.storageProvider).write(key: 'locale', value: code);
    state = AsyncData(Locale(code));
  }
}

class OnboardingController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      await ref.read(legacy.storageProvider).read(key: 'onboarding_complete') ==
      'true';

  Future<void> complete() async {
    await ref
        .read(legacy.storageProvider)
        .write(key: 'onboarding_complete', value: 'true');
    state = const AsyncData(true);
  }
}

class JantokApp extends ConsumerWidget {
  const JantokApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider).value ?? const Locale('kk');
    return MaterialApp(
      title: 'JANTOK',
      debugShowCheckedModeBanner: false,
      theme: JantokTheme.light(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) => ColoredBox(
        color: JantokColors.ivory,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: child!,
          ),
        ),
      ),
      home: const StartupGate(),
    );
  }
}

class StartupGate extends ConsumerWidget {
  const StartupGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.watch(onboardingProvider);
    final auth = ref.watch(legacy.authProvider);
    if (onboarding.isLoading || auth.isLoading) {
      return const SplashScreen();
    }
    if (onboarding.value != true) return const OnboardingScreen();
    return auth.when(
      data: (signedIn) => signedIn ? const SetupGate() : const LoginScreen(),
      loading: () => const SplashScreen(),
      error: (error, _) => LoginScreen(initialError: '$error'),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: JantokBackdrop(
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              JantokWordmark(),
              SizedBox(height: JantokSpace.xl),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context) => const WelcomeFlow();
}

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final selected = Localizations.localeOf(context).languageCode;
    return Semantics(
      label: l.language,
      child: SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'kk', label: Text(l.kazakh)),
          ButtonSegment(value: 'ru', label: Text(l.russian)),
          ButtonSegment(value: 'en', label: Text(l.english)),
        ],
        selected: {selected},
        onSelectionChanged: (value) =>
            ref.read(localeProvider.notifier).select(value.first),
      ),
    );
  }
}

class CompactLanguagePicker extends ConsumerWidget {
  const CompactLanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final selected = Localizations.localeOf(context).languageCode;
    final labels = {'kk': l.kazakh, 'ru': l.russian, 'en': l.english};
    return PopupMenuButton<String>(
      tooltip: l.language,
      icon: const JantokIcon(Icons.language),
      initialValue: selected,
      onSelected: (value) => ref.read(localeProvider.notifier).select(value),
      itemBuilder: (_) => labels.entries
          .map(
            (entry) => PopupMenuItem<String>(
              value: entry.key,
              child: Row(
                children: [
                  if (entry.key == selected) ...[
                    const JantokIcon(Icons.check, size: 18),
                    const SizedBox(width: JantokSpace.sm),
                  ],
                  Flexible(child: Text(entry.value)),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class LoginScreen extends NewAuthScreen {
  const LoginScreen({super.key, super.initialError});
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialScreen});
  final Widget? initialScreen;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  final navigatorKey = GlobalKey<NavigatorState>();
  Widget tab(int i) => switch (i) {
    0 => const HomeScreen(),
    1 => const MenuScreen(),
    2 => const DeliveryScreen(),
    3 => const ClubDashboardScreen(),
    _ => ProfileScreen(onTabRequested: selectTab),
  };
  void selectTab(int next) {
    setState(() => index = next);
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => tab(next)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final destinations = [
      (Icons.home_rounded, l.home),
      (Icons.restaurant_rounded, l.menu),
      (Icons.local_shipping_rounded, l.delivery),
      (Icons.star_rounded, l.club),
      (Icons.person_rounded, l.profile),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) navigatorKey.currentState?.maybePop();
      },
      child: Scaffold(
        body: Navigator(
          key: navigatorKey,
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => widget.initialScreen ?? tab(index),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Material(
              color: JantokColors.cream,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: 72,
                child: Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeInOut,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: index == i
                                ? JantokColors.sageLight
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            clipBehavior: Clip.antiAlias,
                            child: Semantics(
                              button: true,
                              selected: index == i,
                              child: JantokTapTarget(
                                hoverDuration: const Duration(
                                  milliseconds: 180,
                                ),
                                key: ValueKey('main-nav-$i'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => selectTab(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    JantokIcon(
                                      destinations[i].$1,
                                      size: 24,
                                      color: index == i
                                          ? JantokColors.forest
                                          : JantokColors.muted,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      destinations[i].$2,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      style: JantokType.caption.copyWith(
                                        color: index == i
                                            ? JantokColors.forest
                                            : JantokColors.muted,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

abstract class ApiPageState<T extends ConsumerStatefulWidget>
    extends ConsumerState<T> {
  bool loading = true;
  Object? error;
  Future<void> load();
  void beginLoad() => setState(() {
    loading = true;
    error = null;
  });
  void fail(Object value) {
    if (mounted) {
      setState(() {
        loading = false;
        error = value;
      });
    }
  }
}

class HomeScreen extends PersonalizedHomeScreen {
  const HomeScreen({super.key});
}

class MenuScreen extends PersonalizedMenuScreen {
  const MenuScreen({super.key});
}

class MealTile extends ConsumerWidget {
  const MealTile({
    super.key,
    required this.option,
    required this.memberId,
    this.serviceDate,
  });
  final Map<String, dynamic> option;
  final String? memberId;
  final String? serviceDate;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meal = option['meal'] as Map<String, dynamic>;
    final name = _translated(
      meal['translations'],
      Localizations.localeOf(context).languageCode,
      '${meal['code']}',
    );
    final safety = (option['memberSafety'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .where((s) => s['memberId'] == memberId)
        .firstOrNull;
    final safe = safety?['safe'] == true;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Material(
        color: JantokColors.ivory,
        borderRadius: BorderRadius.circular(JantokRadius.field),
        child: JantokTapTarget(
          hoverDuration: const Duration(milliseconds: 180),
          borderRadius: BorderRadius.circular(JantokRadius.field),
          onTap: () => _push(
            context,
            MealDetailsScreen(option: option, memberId: memberId),
          ),
          child: Padding(
            padding: const EdgeInsets.all(JantokSpace.sm),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: safe
                          ? const [
                              JantokColors.sageLight,
                              JantokColors.sageLight,
                            ]
                          : const [JantokColors.peach, JantokColors.peach],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: JantokIcon(
                    safe
                        ? Icons.restaurant_rounded
                        : Icons.warning_amber_rounded,
                    color: safe ? JantokColors.forest : JantokColors.danger,
                  ),
                ),
                const SizedBox(width: JantokSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _mealType(
                          context,
                          '${option['mealType']}',
                        ).toUpperCase(),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: JantokColors.gold,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .66,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${meal['caloriesKcal']} kcal · ${meal['servingWeightGrams']} g',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (serviceDate == null)
                  const JantokIcon(Icons.chevron_right_rounded)
                else
                  IconButton(
                    tooltip: AppLocalizations.of(context).save,
                    onPressed: safe && memberId != null
                        ? () async {
                            try {
                              await ref
                                  .read(legacy.apiProvider)
                                  .call(
                                    'POST',
                                    '/members/$memberId/meal-selections',
                                    body: {
                                      'mealId': meal['id'],
                                      'serviceDate': serviceDate,
                                      'mealType': option['mealType'],
                                      'removedIngredientIds': <String>[],
                                      'addedIngredientIds': <String>[],
                                      'addonIds': <String>[],
                                    },
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppLocalizations.of(context)
                                          .settingsApplied,
                                    ),
                                  ),
                                );
                              }
                            } catch (caught) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('$caught')),
                                );
                              }
                            }
                          }
                        : null,
                    icon: const JantokIcon(Icons.check_circle_rounded),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MealDetailsScreen extends StatelessWidget {
  const MealDetailsScreen({super.key, required this.option, this.memberId});
  final Map<String, dynamic> option;
  final String? memberId;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final meal = option['meal'] as Map<String, dynamic>;
    final locale = Localizations.localeOf(context).languageCode;
    final name = _translated(meal['translations'], locale, '${meal['code']}');
    final safety = (option['memberSafety'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .where((s) => s['memberId'] == memberId)
        .firstOrNull;
    final safe = safety?['safe'] == true;
    final ingredients = meal['ingredients'] as List<dynamic>? ?? [];
    final risks = meal['allergenRisks'] as List<dynamic>? ?? [];
    final reviews = meal['reviews'] as List<dynamic>? ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(l.mealDetails)),
      body: JantokBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const FoodPhotoFallback(height: 260),
            const SizedBox(height: JantokSpace.md),
            Text(name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: JantokSpace.sm),
            Wrap(
              spacing: JantokSpace.xs,
              runSpacing: JantokSpace.xs,
              children: [
                _MealMetric(
                  icon: Icons.local_fire_department_rounded,
                  text: l.calories(meal['caloriesKcal']),
                ),
                _MealMetric(
                  icon: Icons.scale_rounded,
                  text: l.grams(meal['servingWeightGrams']),
                ),
                _MealMetric(
                  icon: safe
                      ? Icons.verified_user_rounded
                      : Icons.warning_amber,
                  text: safe ? l.safeForMember : l.allergyWarning,
                ),
              ],
            ),
            const SizedBox(height: JantokSpace.md),
            Card(
              color: safe
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: JantokIcon(
                  safe ? Icons.verified_user : Icons.warning_amber,
                ),
                title: Text(safe ? l.safeForMember : l.allergyWarning),
                subtitle:
                    safety == null ||
                        (safety['reasons'] as List<dynamic>? ?? []).isEmpty
                    ? null
                    : Text((safety['reasons'] as List<dynamic>).join('\n')),
              ),
            ),
            _Section(
              title: l.composition,
              children: ingredients.map((raw) {
                final i =
                    (raw as Map<String, dynamic>)['ingredient']
                        as Map<String, dynamic>;
                return Text('• ${i['nameRu'] ?? i['code']}');
              }).toList(),
            ),
            _Section(
              title: l.allergens,
              children: risks.isEmpty
                  ? [Text(l.empty)]
                  : risks.map((raw) {
                      final a =
                          (raw as Map<String, dynamic>)['allergen']
                              as Map<String, dynamic>;
                      return Text('• ${a['nameRu'] ?? a['code']}');
                    }).toList(),
            ),
            _Section(
              title: l.reviews,
              children: reviews.isEmpty
                  ? [Text(l.empty)]
                  : reviews.map((raw) {
                      final r = raw as Map<String, dynamic>;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text('${r['rating']} ★'),
                        title: Text('${r['comment'] ?? ''}'),
                      );
                    }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class DeliveryScreen extends ConsumerStatefulWidget {
  const DeliveryScreen({super.key});
  @override
  ConsumerState<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends ApiPageState<DeliveryScreen> {
  Map<String, dynamic>? tracking;
  bool noDelivery = false;
  Timer? refreshTimer;
  bool refreshing = false;
  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted &&
          !loading &&
          !refreshing &&
          ModalRoute.of(context)?.isCurrent == true) {
        load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Future<void> load({bool silent = false}) async {
    if (refreshing) return;
    refreshing = true;
    if (!silent && !loading) beginLoad();
    try {
      final api = ref.read(legacy.apiProvider);
      final subscription = await api.call('GET', '/subscriptions/current');
      final days = subscription['serviceDays'] as List<dynamic>? ?? [];
      final withDelivery = days
          .cast<Map<String, dynamic>>()
          .where((d) => d['dailyFulfillment'] != null)
          .toList();
      if (withDelivery.isEmpty) {
        if (mounted) {
          setState(() {
            noDelivery = true;
            loading = false;
          });
        }
        return;
      }
      final fulfillment =
          withDelivery.first['dailyFulfillment'] as Map<String, dynamic>;
      final value = await api.call(
        'GET',
        '/deliveries/daily-orders/${fulfillment['id']}/tracking',
      );
      if (mounted) {
        setState(() {
          tracking = value;
          noDelivery = false;
          loading = false;
        });
      }
    } catch (caught) {
      if (!silent) fail(caught);
    } finally {
      refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final courier = tracking?['courier'] as Map<String, dynamic>?;
    final point = tracking?['tracking'] as Map<String, dynamic>?;
    final eta = tracking?['eta'] as Map<String, dynamic>?;
    final phone = courier?['phone']?.toString();
    final status = '${tracking?['status'] ?? ''}'.toUpperCase();
    final rawSlot = tracking?['slot'];
    final slotLabel = deliveryWindowLabel(rawSlot, l);
    final trackingUrl = point?['url']?.toString();
    final whatsapp = ref.watch(supportWhatsappProvider).value;
    // Nine operational statuses are shown to the family as four steps.
    const stageGroups = [
      ['PLANNED', 'PREPARING', 'PACKING'],
      ['READY', 'COURIER_ASSIGNED', 'PICKED_UP'],
      ['ON_THE_WAY', 'ARRIVED'],
      ['DELIVERED'],
    ];
    final currentStage = stageGroups.indexWhere(
      (group) => group.contains(status),
    );
    final activeStage = currentStage < 0 ? 0 : currentStage;
    final stages = stageGroups;
    final labels = switch (locale) {
      'ru' => ['Готовится', 'Передан курьеру', 'Курьер в пути', 'Доставлено'],
      'en' => ['Preparing', 'With the courier', 'On the way', 'Delivered'],
      _ => ['Дайындалуда', 'Курьерге берілді', 'Курьер жолда', 'Жеткізілді'],
    };
    return JantokBackdrop(
      child: SafeArea(
        bottom: false,
        child: AsyncStateView(
          loading: loading,
          error: error,
          onRetry: load,
          child: RefreshIndicator(
            onRefresh: load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              children: [
                Text(
                  l.delivery,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 24),
                ),
                Text(
                  slotLabel,
                  style: const TextStyle(
                    color: JantokColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                if (noDelivery)
                  _EmptyCard(icon: Icons.local_shipping_rounded, text: l.empty)
                else ...[
                  Container(
                    height: 138,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: JantokColors.sky,
                      borderRadius: BorderRadius.circular(JantokRadius.card),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 20,
                          right: 20,
                          top: 70,
                          child: Container(height: 3, color: Colors.white),
                        ),
                        Positioned(
                          left: 50,
                          top: 35,
                          bottom: 0,
                          child: Container(width: 8, color: Colors.white),
                        ),
                        Positioned(
                          right: 65,
                          top: 0,
                          bottom: 0,
                          child: Container(width: 8, color: Colors.white),
                        ),
                        Positioned(
                          right: 25,
                          top: 38,
                          child: JantokIcon(
                            Icons.location_on_rounded,
                            color: JantokColors.forest,
                            size: 32,
                          ),
                        ),
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 270),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: JantokColors.forest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              eta?['eta'] == null
                                  ? l.etaUnavailable
                                  : '${l.nextDelivery}: ${eta?['eta']}',
                              maxLines: 3,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        if (point?['latitude'] != null)
                          Positioned(
                            left: 9,
                            bottom: 3,
                            child: Text(
                              '${point?['latitude']}, ${point?['longitude']}',
                              style: const TextStyle(
                                color: JantokColors.forestSoft,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  JantokSurface(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const JantokIconBadge(Icons.person_rounded),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    switch (locale) {
                                      'ru' => 'Курьер',
                                      'en' => 'Courier',
                                      _ => 'Курьер',
                                    },
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    courier?['name']?.toString() ??
                                        l.trackingUnavailable,
                                    style: const TextStyle(
                                      color: JantokColors.muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: phone == null
                                ? null
                                : () => launchUrl(
                                    Uri(scheme: 'tel', path: phone),
                                  ),
                            style: FilledButton.styleFrom(
                              backgroundColor: JantokColors.sky,
                              foregroundColor: JantokColors.forest,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: const JantokIcon(
                              Icons.phone_rounded,
                              size: 17,
                            ),
                            label: Text(l.callCourier),
                          ),
                        ),
                        if (trackingUrl != null &&
                            trackingUrl.startsWith('https://')) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () => launchUrl(
                                Uri.parse(trackingUrl),
                                mode: LaunchMode.externalApplication,
                              ),
                              icon: const JantokIcon(
                                Icons.map_rounded,
                                size: 17,
                              ),
                              label: Text(l.openCourierMap),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  JantokSurface(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        for (var i = 0; i < stages.length; i++)
                          _DeliveryStep(
                            label: labels[i],
                            complete: i <= activeStage,
                            current: i == activeStage,
                            last: i == stages.length - 1,
                          ),
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.contactSupport,
                                style: const TextStyle(
                                  color: JantokColors.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (whatsapp != null)
                              TextButton(
                                onPressed: () => openWhatsappSupport(whatsapp),
                                child: Text(l.whatsappSupport),
                              )
                            else
                              TextButton(
                                onPressed: () =>
                                    _push(context, const SupportScreen()),
                                child: Text(l.support),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeliveryStep extends StatelessWidget {
  const _DeliveryStep({
    required this.label,
    required this.complete,
    required this.current,
    required this.last,
  });
  final String label;
  final bool complete;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 15,
        child: Column(
          children: [
            Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: current
                    ? Colors.white
                    : complete
                    ? JantokColors.forestSoft
                    : JantokColors.border,
                border: current
                    ? Border.all(color: JantokColors.forest, width: 3)
                    : null,
              ),
            ),
            if (!last)
              Container(
                width: 2,
                height: 22,
                color: complete ? JantokColors.forestSoft : JantokColors.border,
              ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: complete ? JantokColors.ink : JantokColors.muted,
            fontSize: 14,
            fontWeight: current ? FontWeight.w600 : FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class ClubDashboardScreen extends ConsumerStatefulWidget {
  const ClubDashboardScreen({super.key});
  @override
  ConsumerState<ClubDashboardScreen> createState() =>
      _ClubDashboardScreenState();
}

class _ClubDashboardScreenState extends ApiPageState<ClubDashboardScreen> {
  Map<String, dynamic>? data;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final value = await ref
          .read(legacy.apiProvider)
          .call('GET', '/loyalty/club');
      if (mounted) {
        setState(() {
          data = value;
          loading = false;
        });
      }
    } catch (caught) {
      fail(caught);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final wallet = data?['wallet'] as Map<String, dynamic>?;
    final membership = data?['membership'] as Map<String, dynamic>?;
    final tier = membership?['tier'] as Map<String, dynamic>?;
    final next = data?['nextTier'] as Map<String, dynamic>?;
    final cycles =
        (membership?['qualifyingPaidCycles'] as num?)?.toDouble() ?? 0;
    final threshold = (next?['thresholdPaidCycles'] as num?)?.toDouble() ?? 1;
    final friends = data?['invitedFriends'] as List<dynamic>? ?? [];
    final history = data?['history'] as List<dynamic>? ?? [];
    final referralCode = '${data?['referralCode'] ?? '—'}';
    return JantokBackdrop(
      child: SafeArea(
        bottom: false,
        child: AsyncStateView(
          loading: loading,
          error: error,
          onRetry: load,
          child: RefreshIndicator(
            onRefresh: load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              children: [
                Text(
                  'JANTOK CLUB',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [JantokColors.lavender, JantokColors.lavender],
                    ),
                    borderRadius: BorderRadius.circular(JantokRadius.hero),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (locale) {
                          'ru' => 'Доступные бонусы',
                          'en' => 'Available bonuses',
                          _ => 'Қолжетімді бонустар',
                        },
                        style: const TextStyle(
                          color: JantokColors.ink,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '${wallet?['availableKzt'] ?? 0}',
                        style: const TextStyle(
                          color: JantokColors.ink,
                          fontSize: 20,
                          height: 1.08,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        switch (locale) {
                          'ru' =>
                            'В резерве: ${wallet?['reservedKzt'] ?? 0} · 1 бонус = 1 ₸',
                          'en' =>
                            'Reserved: ${wallet?['reservedKzt'] ?? 0} · 1 bonus = 1 ₸',
                          _ =>
                            'Резервте: ${wallet?['reservedKzt'] ?? 0} · 1 бонус = 1 ₸',
                        },
                        style: const TextStyle(
                          color: JantokColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tier?[locale == 'kk'
                                          ? 'nameKk'
                                          : locale == 'en'
                                          ? 'nameEn'
                                          : 'nameRu']
                                      ?.toString() ??
                                  'JANTOK CLUB',
                              style: const TextStyle(
                                color: JantokColors.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            '${cycles.toInt()} / ${threshold.toInt()}',
                            style: const TextStyle(
                              color: JantokColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (cycles / threshold).clamp(0, 1),
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                        backgroundColor: JantokColors.translucentSage,
                        color: JantokColors.forestSoft,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                JantokSurface(
                  color: JantokColors.goldLight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (locale) {
                          'ru' => 'Преимущества уровня',
                          'en' => 'Tier benefits',
                          _ => 'Деңгей артықшылықтары',
                        },
                        style: const TextStyle(
                          color: JantokColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tier?[locale == 'kk'
                                    ? 'descriptionKk'
                                    : locale == 'en'
                                    ? 'descriptionEn'
                                    : 'descriptionRu']
                                ?.toString() ??
                            l.progress,
                        style: const TextStyle(
                          color: JantokColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                JantokSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (locale) {
                          'ru' => 'Пригласить друга',
                          'en' => 'Invite a friend',
                          _ => 'Досты шақыру',
                        },
                        style: const TextStyle(
                          color: JantokColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: JantokColors.goldLight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          referralCode,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: referralCode == '—'
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: referralCode),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(switch (locale) {
                                        'ru' => 'Код скопирован',
                                        'en' => 'Code copied',
                                        _ => 'Код көшірілді',
                                      }),
                                    ),
                                  );
                                }
                              },
                        icon: const JantokIcon(Icons.copy_rounded, size: 16),
                        label: Text(switch (locale) {
                          'ru' => 'Скопировать',
                          'en' => 'Copy',
                          _ => 'Көшіру',
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l.invitedFriends,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (friends.isEmpty)
                  Text(
                    l.empty,
                    style: const TextStyle(color: JantokColors.muted),
                  )
                else
                  ...friends.map((raw) {
                    final friend = raw as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: JantokColors.sageLight,
                            child: Text(
                              '${friend['displayName'] ?? '?'}'.substring(0, 1),
                              style: const TextStyle(color: JantokColors.ink),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${friend['displayName'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            switch ('${friend['status']}') {
                              'QUALIFIED' => flowText(
                                context,
                                'Бонус начислен',
                                'Бонус есептелді',
                                'Reward earned',
                              ),
                              'REGISTERED' => flowText(
                                context,
                                'Зарегистрирован',
                                'Тіркелген',
                                'Registered',
                              ),
                              _ => flowText(
                                context,
                                'Ожидает',
                                'Күтілуде',
                                'Pending',
                              ),
                            },
                            style: const TextStyle(
                              color: JantokColors.forest,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 16),
                Text(switch (locale) {
                  'ru' => 'История',
                  'en' => 'History',
                  _ => 'Тарих',
                }, style: Theme.of(context).textTheme.titleMedium),
                if (history.isEmpty)
                  Text(
                    l.empty,
                    style: const TextStyle(color: JantokColors.muted),
                  ),
                for (final raw in history.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _bonusReason(context, raw as Map),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '${raw['amountKzt'] ?? 0}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.onTabRequested});
  final ValueChanged<int>? onTabRequested;
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ApiPageState<ProfileScreen> {
  Map<String, dynamic>? household;
  Map<String, dynamic>? preferences;
  Map<String, dynamic>? subscription;
  Map<String, dynamic>? club;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final api = ref.read(legacy.apiProvider);
      final values = await Future.wait([
        api.call('GET', '/household'),
        api.call('GET', '/support/notification-preferences'),
      ]);
      Future<Map<String, dynamic>?> optional(String path) async {
        try {
          return await api.call('GET', path);
        } catch (_) {
          return null;
        }
      }

      final extra = await Future.wait([
        optional('/subscriptions/current'),
        optional('/loyalty/club'),
      ]);
      if (mounted) {
        setState(() {
          household = values[0];
          preferences = values[1];
          subscription = extra[0];
          club = extra[1];
          loading = false;
        });
      }
    } catch (caught) {
      fail(caught);
    }
  }

  Future<void> updatePreference(String key, bool value) async {
    final next = {
      ...?preferences,
      key: value,
      'locale': Localizations.localeOf(context).languageCode,
    };
    final saved = await ref
        .read(legacy.apiProvider)
        .call('PATCH', '/support/notification-preferences', body: next);
    if (mounted) setState(() => preferences = saved);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final members = household?['members'] as List<dynamic>? ?? [];
    final addresses = household?['addresses'] as List<dynamic>? ?? [];
    final first = members.isEmpty
        ? null
        : members.first as Map<String, dynamic>;
    final displayName = '${first?['firstName'] ?? 'JANTOK'}';
    final serviceDays = subscription?['serviceDays'] as List<dynamic>? ?? [];
    final remaining =
        subscription?['summary']?['remainingDays'] ??
        serviceDays
            .where((day) => day is Map && day['status'] == 'PLANNED')
            .length;
    final wallet = club?['wallet'] as Map<String, dynamic>?;
    // The second adult shares the menu and deliveries; owner-only sections
    // (billing, addresses, profiles) are hidden instead of failing.
    final isCoAdult = household?['access'] == 'CO_ADULT';
    return JantokBackdrop(
      child: SafeArea(
        bottom: false,
        child: AsyncStateView(
          loading: loading,
          error: error,
          onRetry: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [JantokColors.forestDeep, JantokColors.forestSoft],
                  ),
                  borderRadius: BorderRadius.circular(JantokRadius.hero),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: JantokColors.sageLight,
                      child: Text(
                        displayName.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: JantokColors.forestDeep,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ProfileStat(
                          value: '$remaining',
                          label: switch (locale) {
                            'ru' => 'оплаченных дней',
                            'en' => 'paid days',
                            _ => 'төленген күн',
                          },
                        ),
                        _ProfileStat(
                          value: '${wallet?['availableKzt'] ?? '—'}',
                          label: switch (locale) {
                            'ru' => 'бонусов',
                            'en' => 'bonuses',
                            _ => 'бонус',
                          },
                        ),
                        _ProfileStat(
                          value: '${members.length}',
                          label: switch (locale) {
                            'ru' =>
                              members.length % 10 == 1 &&
                                      members.length % 100 != 11
                                  ? 'участник'
                                  : members.length % 10 >= 2 &&
                                        members.length % 10 <= 4 &&
                                        (members.length % 100 < 12 ||
                                            members.length % 100 > 14)
                                  ? 'участника'
                                  : 'участников',
                            'en' => members.length == 1 ? 'member' : 'members',
                            _ => 'қатысушы',
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!isCoAdult) ...[
                const SizedBox(height: 16),
                Text(switch (locale) {
                  'ru' => 'Моя семья и адреса',
                  'en' => 'Family and addresses',
                  _ => 'Отбасы және мекенжайлар',
                }, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ProfileSummaryTile(
                        icon: Icons.people_rounded,
                        title: l.family,
                        subtitle: '${members.length}',
                        onTap: () => _push(context, const FamilyScreen()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ProfileSummaryTile(
                        icon: Icons.place_rounded,
                        title: l.addresses,
                        subtitle: '${addresses.length}',
                        onTap: () => _push(
                          context,
                          AddressBookScreen(
                            onTabRequested: widget.onTabRequested,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(switch (locale) {
                'ru' => 'Разделы',
                'en' => 'Sections',
                _ => 'Бөлімдер',
              }, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              _NavTile(Icons.group_add_rounded, switch (locale) {
                'ru' => 'Второй взрослый',
                'en' => 'Second adult',
                _ => 'Екінші ересек',
              }, () => _push(context, const FamilySharingScreen())),
              if (!isCoAdult) ...[
                _NavTile(
                  Icons.person_rounded,
                  switch (locale) {
                    'ru' => 'Личные данные',
                    'en' => 'Personal details',
                    _ => 'Жеке мәліметтер',
                  },
                  () => _push(
                    context,
                    first == null
                        ? const FamilyScreen()
                        : FamilySetupFlow(editMemberId: '${first['id']}'),
                  ),
                ),
                _NavTile(
                  Icons.family_restroom,
                  '${l.family} (${members.length})',
                  () => _push(context, const FamilyScreen()),
                ),
                _NavTile(
                  Icons.location_on_rounded,
                  l.addresses,
                  () => _push(
                    context,
                    AddressBookScreen(onTabRequested: widget.onTabRequested),
                  ),
                ),
                _NavTile(
                  Icons.inventory_2_rounded,
                  l.subscription,
                  () => _push(context, const SubscriptionScreen()),
                ),
                _NavTile(
                  Icons.payments_rounded,
                  l.payments,
                  () => _push(context, const PaymentsScreen()),
                ),
              ],
              _NavTile(
                Icons.star_rounded,
                l.myReviews,
                () => _push(context, const ReviewsScreen()),
              ),
              if (ref.watch(supportWhatsappProvider).value case final whatsapp?)
                _NavTile(
                  Icons.chat_rounded,
                  l.whatsappSupport,
                  () => openWhatsappSupport(whatsapp),
                ),
              _NavTile(
                Icons.support_agent,
                l.support,
                () => _push(context, const SupportScreen()),
              ),
              const SizedBox(height: 16),
              const LanguagePicker(),
              const SizedBox(height: 16),
              Text(
                l.notifications,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  title: Text(l.serviceNotifications),
                  value: preferences?['servicePushEnabled'] == true,
                  onChanged: (v) => updatePreference('servicePushEnabled', v),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  title: Text(l.marketingNotifications),
                  value: preferences?['marketingPushEnabled'] == true,
                  onChanged: (v) => updatePreference('marketingPushEnabled', v),
                ),
              ),
              _NavTile(
                Icons.devices,
                l.sessions,
                () => _push(context, const SessionsScreen()),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(legacy.authProvider.notifier).logout();
                  if (!context.mounted) return;
                  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const StartupGate()),
                    (_) => false,
                  );
                },
                icon: const JantokIcon(Icons.logout),
                label: Text(l.logout),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _confirmDeleteAccount(context),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                icon: const JantokIcon(Icons.delete_forever_rounded),
                label: Text(l.deleteAccount),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.deleteAccountTitle),
        content: Text(l.deleteAccountBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l.deleteAccountConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final api = ref.read(legacy.apiProvider);
    try {
      await api.call('DELETE', '/auth/account');
    } on ApiException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.code == 'ACTIVE_SUBSCRIPTION_EXISTS'
                ? l.deleteAccountActiveSubscription
                : error.message,
          ),
        ),
      );
      return;
    }
    await api.clear();
    ref.invalidate(legacy.authProvider);
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const StartupGate()),
      (_) => false,
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: JantokColors.paleInk,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

class _ProfileSummaryTile extends StatelessWidget {
  const _ProfileSummaryTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: JantokColors.sageLight,
    borderRadius: BorderRadius.circular(24),
    child: JantokTapTarget(
      hoverDuration: const Duration(milliseconds: 180),
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 90,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.white,
                foregroundColor: JantokColors.forest,
                child: JantokIcon(icon, size: 19),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: JantokColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: JantokColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});
  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ApiPageState<FamilyScreen> {
  Map<String, dynamic>? household;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final value = await ref
          .read(legacy.apiProvider)
          .call('GET', '/household');
      if (mounted) {
        setState(() {
          household = value;
          loading = false;
        });
      }
    } catch (caught) {
      fail(caught);
    }
  }

  Future<void> addMember() async {
    await _push(context, const FamilySetupFlow());
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final members = household?['members'] as List<dynamic>? ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(l.family)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: addMember,
        icon: const JantokIcon(Icons.person_add),
        label: Text(l.addMember),
      ),
      body: AsyncStateView(
        loading: loading,
        error: error,
        onRetry: load,
        child: ListView(
          padding: const EdgeInsets.all(JantokSpace.lg),
          children: [
            ...members.map((raw) {
              final member = raw as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: JantokIcon(Icons.person_rounded),
                  ),
                  title: Text('${member['firstName']}'),
                  subtitle: Text('${member['birthDate']}'.split('T').first),
                  trailing: IconButton(
                    tooltip: l.recommendation,
                    onPressed: () => _push(
                      context,
                      RecommendationScreen(
                        memberId: '${member['id']}',
                        memberName: '${member['firstName']}',
                      ),
                    ),
                    icon: const JantokIcon(Icons.auto_awesome),
                  ),
                  onTap: () => _push(
                    context,
                    QuestionnaireStage8Screen(
                      memberId: '${member['id']}',
                      memberName: '${member['firstName']}',
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: JantokSpace.md),
            OutlinedButton.icon(
              onPressed: () => _push(context, const AddressBookScreen()),
              icon: const JantokIcon(Icons.location_on_rounded),
              label: Text(l.deliveryAddress),
            ),
          ],
        ),
      ),
    );
  }
}

class RecommendationScreen extends ConsumerStatefulWidget {
  const RecommendationScreen({
    super.key,
    required this.memberId,
    required this.memberName,
  });

  final String memberId;
  final String memberName;

  @override
  ConsumerState<RecommendationScreen> createState() =>
      _RecommendationScreenState();
}

class _RecommendationScreenState extends ConsumerState<RecommendationScreen> {
  Map<String, dynamic>? recommendation;
  Object? error;
  bool loading = false;

  Future<void> calculate() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final start = DateTime.now().add(const Duration(days: 2));
      final value = await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/members/${widget.memberId}/recommendations',
            body: {
              'serviceStartDate': start.toIso8601String().split('T').first,
            },
          );
      if (mounted) setState(() => recommendation = value);
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final data = recommendation;
    final blocked = data?['blockedMeals'] as Map<String, dynamic>? ?? const {};
    return Scaffold(
      appBar: AppBar(title: Text('${l.recommendation} · ${widget.memberName}')),
      body: ListView(
        padding: const EdgeInsets.all(JantokSpace.lg),
        children: [
          if (error != null) ...[
            Card(
              child: ListTile(
                leading: const JantokIcon(Icons.error_rounded),
                title: Text('$error'),
                trailing: TextButton(
                  onPressed: calculate,
                  child: Text(l.retry),
                ),
              ),
            ),
            const SizedBox(height: JantokSpace.md),
          ],
          if (data == null)
            _EmptyCard(icon: Icons.auto_awesome_rounded, text: l.empty)
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(JantokSpace.md),
                child: Wrap(
                  spacing: JantokSpace.lg,
                  runSpacing: JantokSpace.md,
                  children: [
                    _Metric(
                      label: l.calories('${data['caloriesKcal']}'),
                      value: '${data['recommendedPortion']}',
                    ),
                    _Metric(
                      label: 'P',
                      value: l.grams('${data['proteinGrams']}'),
                    ),
                    _Metric(label: 'F', value: l.grams('${data['fatGrams']}')),
                    _Metric(label: 'C', value: l.grams('${data['carbGrams']}')),
                  ],
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const JantokIcon(Icons.verified_user_rounded),
                title: Text(l.safeForMember),
                subtitle: Text(
                  '${(data['allowedMealIds'] as List<dynamic>? ?? const []).length} · '
                  '${l.allergy}: ${blocked.length}',
                ),
              ),
            ),
          ],
          const SizedBox(height: JantokSpace.md),
          FilledButton.icon(
            onPressed: loading ? null : calculate,
            icon: loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const JantokIcon(Icons.calculate_rounded),
            label: Text(l.generateRecommendation),
          ),
        ],
      ),
    );
  }
}

class QuestionnaireStage8Screen extends StatelessWidget {
  const QuestionnaireStage8Screen({
    super.key,
    required this.memberId,
    required this.memberName,
  });
  final String memberId;
  final String memberName;
  @override
  Widget build(BuildContext context) => FamilySetupFlow(editMemberId: memberId);
}

class SubscriptionScreen extends DemoSubscriptionScreen {
  const SubscriptionScreen({super.key});
}

class GuestScreen extends ConsumerStatefulWidget {
  const GuestScreen({super.key, required this.subscription});
  final Map<String, dynamic> subscription;

  @override
  ConsumerState<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends ConsumerState<GuestScreen> {
  final name = TextEditingController();
  final bonuses = TextEditingController(text: '0');
  Map<String, dynamic>? quote;
  Object? error;
  bool loading = false;
  String? selectedDate;
  String? result;

  List<String> get dates =>
      (widget.subscription['serviceDays'] as List<dynamic>? ?? const [])
          .where((day) => day['status'] == 'PLANNED')
          .map((day) => '${day['serviceDate']}'.split('T').first)
          .toList();

  Future<void> calculate() async {
    final date = selectedDate ?? dates.firstOrNull;
    if (name.text.trim().isEmpty || date == null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/subscriptions/${widget.subscription['id']}/guest-quotes',
            body: {
              'displayName': name.text.trim(),
              'serviceDates': [date],
              'nutritionSnapshot': <String, dynamic>{},
              'allergySnapshot': <String, dynamic>{},
              'bonusKzt': int.tryParse(bonuses.text) ?? 0,
            },
          );
      if (mounted) setState(() => quote = value);
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> checkout() async {
    if (quote == null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/subscriptions/${widget.subscription['id']}/change-checkout',
            body: {
              'quoteId': quote!['id'],
              'idempotencyKey': 'mobile-guest-${quote!['id']}',
            },
          );
      if (mounted) setState(() => result = '${value['status'] ?? 'PENDING'}');
    } catch (caught) {
      if (mounted) setState(() => error = caught);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    selectedDate ??= dates.firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(l.guest)),
      body: ListView(
        padding: const EdgeInsets.all(JantokSpace.lg),
        children: [
          TextField(
            controller: name,
            decoration: InputDecoration(labelText: l.firstName),
          ),
          const SizedBox(height: JantokSpace.sm),
          DropdownButtonFormField<String>(
            initialValue: selectedDate,
            decoration: InputDecoration(labelText: l.calendar),
            items: dates
                .map((date) => DropdownMenuItem(value: date, child: Text(date)))
                .toList(),
            onChanged: (value) => setState(() {
              selectedDate = value;
              quote = null;
            }),
          ),
          const SizedBox(height: JantokSpace.sm),
          TextField(
            controller: bonuses,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l.bonusesToSpend),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: JantokSpace.sm),
              child: Text(
                '$error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: JantokSpace.md),
          FilledButton.tonal(
            onPressed: loading ? null : calculate,
            child: Text(l.quote),
          ),
          if (quote != null) ...[
            ListTile(
              title: Text(l.total),
              trailing: Text(formatKzt(quote!['cashKzt'] ?? 0)),
            ),
            FilledButton(
              onPressed: loading ? null : checkout,
              child: Text(l.pay),
            ),
          ],
          if (result != null)
            ListTile(
              leading: const JantokIcon(Icons.schedule),
              title: Text(l.paymentPending),
              subtitle: Text(result!),
            ),
        ],
      ),
    );
  }
}

class CheckoutScreen extends DemoCheckoutScreen {
  const CheckoutScreen({super.key});
}

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});
  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ApiPageState<PaymentsScreen> {
  List<dynamic> history = [], methods = [];
  String statusLabel(dynamic value) => switch ('$value') {
    'PAID' || 'CAPTURED' => flowText(context, 'Оплачено', 'Төленді', 'Paid'),
    'REFUNDED' => flowText(context, 'Возвращено', 'Қайтарылды', 'Refunded'),
    'PARTIALLY_REFUNDED' => flowText(
      context,
      'Частичный возврат',
      'Ішінара қайтарылды',
      'Partially refunded',
    ),
    'FAILED' => flowText(
      context,
      'Не удалось оплатить',
      'Төлем орындалмады',
      'Payment failed',
    ),
    'CANCELLED' ||
    'CANCELED' => flowText(context, 'Отменено', 'Бас тартылды', 'Cancelled'),
    _ => flowText(
      context,
      'Ожидает оплаты',
      'Төлем күтілуде',
      'Awaiting payment',
    ),
  };
  String paymentDate(dynamic value) {
    final date = DateTime.tryParse('$value');
    return date == null
        ? ''
        : DateFormat(
            'd MMM y, HH:mm',
            Localizations.localeOf(context).languageCode,
          ).format(date.toLocal());
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final api = ref.read(legacy.apiProvider);
      final values = await Future.wait([
        api.callList('GET', '/payments/history'),
        api.callList('GET', '/payments/methods'),
      ]);
      if (mounted) {
        setState(() {
          history = values[0];
          methods = values[1];
          loading = false;
        });
      }
    } catch (e) {
      fail(e);
    }
  }

  Future<void> requestRefund(Map<String, dynamic> purchase) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.refund),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reason,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(labelText: l.refundReason),
            validator: (v) => (v?.trim().length ?? 0) < 3
                ? flowText(
                    context,
                    'Укажите причину: минимум 3 символа',
                    'Себепті жазыңыз: кемінде 3 таңба',
                    'Enter a reason: at least 3 characters',
                  )
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: Text(l.refund),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    beginLoad();
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/payments/refunds',
            body: {
              'purchaseId': purchase['id'],
              'idempotencyKey': 'mobile-refund-${purchase['id']}',
              'reason': reason.text.trim(),
            },
          );
      await load();
    } catch (caught) {
      fail(caught);
    }
  }

  Future<void> showPayment(Map<String, dynamic> purchase) async {
    final l = AppLocalizations.of(context);
    final receipts = purchase['receipts'] as List<dynamic>? ?? const [];
    final refunds = purchase['refunds'] as List<dynamic>? ?? const [];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(JantokSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                formatKzt(purchase['cashKzt'] ?? 0),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                '${statusLabel(purchase['status'])} · ${paymentDate(purchase['createdAt'])}',
              ),
              const SizedBox(height: JantokSpace.sm),
              Text('${l.receipts}: ${receipts.length}'),
              Text('${l.refunds}: ${refunds.length}'),
              const SizedBox(height: JantokSpace.md),
              if (purchase['status'] == 'CAPTURED' ||
                  purchase['status'] == 'PAID')
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    requestRefund(purchase);
                  },
                  icon: const JantokIcon(Icons.undo),
                  label: Text(l.refund),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.payments)),
      body: AsyncStateView(
        loading: loading,
        error: error,
        onRetry: load,
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.all(JantokSpace.lg),
            children: [
              Text(
                l.savedMethods,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (methods.isEmpty) Text(l.empty),
              ...methods.map(
                (m) => ListTile(
                  leading: const JantokIcon(Icons.credit_card),
                  title: Text(
                    '${m['brand'] ?? 'Card'} •••• ${m['last4'] ?? ''}',
                  ),
                  subtitle: Text(m['mandateActive'] == true ? l.autoRenew : ''),
                ),
              ),
              const Divider(),
              Text(
                l.paymentHistory,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (history.isEmpty) Text(l.empty),
              ...history.map((raw) {
                final p = raw as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    title: Text(formatKzt(p['cashKzt'] ?? 0)),
                    subtitle: Text(
                      '${statusLabel(p['status'])} · ${paymentDate(p['createdAt'])}',
                    ),
                    trailing: const JantokIcon(Icons.receipt_long),
                    onTap: () => showPayment(p),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class AddonsScreen extends DemoAddonsScreen {
  const AddonsScreen({super.key});
}

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});
  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ApiPageState<SupportScreen> {
  List<dynamic> threads = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final v = await ref
          .read(legacy.apiProvider)
          .callList('GET', '/support/threads');
      if (mounted) {
        setState(() {
          threads = v;
          loading = false;
        });
      }
    } catch (e) {
      fail(e);
    }
  }

  Future<void> create() async {
    final controller = TextEditingController();
    XFile? photo;
    final value = await showDialog<String>(
      useRootNavigator: false,
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(AppLocalizations.of(context).newRequest),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: controller, minLines: 3, maxLines: 6),
              const SizedBox(height: JantokSpace.sm),
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 85,
                  );
                  if (selected != null) setDialogState(() => photo = selected);
                },
                icon: const JantokIcon(Icons.add_photo_alternate_rounded),
                label: Text(
                  photo == null
                      ? AppLocalizations.of(context).attachPhoto
                      : AppLocalizations.of(context).photoReady,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(AppLocalizations.of(context).save),
            ),
          ],
        ),
      ),
    );
    if (value == null || value.isEmpty) return;
    final attachment = photo == null
        ? null
        : await ref.read(legacy.apiProvider).uploadSupportPhoto(photo!);
    await ref
        .read(legacy.apiProvider)
        .call(
          'POST',
          '/support/threads',
          body: {
            'reason': 'OTHER',
            'subject': value.length > 80 ? value.substring(0, 80) : value,
            'body': value,
            'clientMessageId':
                'mobile-${DateTime.now().microsecondsSinceEpoch}',
            'attachments': attachment == null ? [] : [attachment],
          },
        );
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.support)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: create,
        icon: const JantokIcon(Icons.add),
        label: Text(l.newRequest),
      ),
      body: AsyncStateView(
        loading: loading,
        error: error,
        onRetry: load,
        child: ListView(
          padding: const EdgeInsets.all(JantokSpace.lg),
          children: [
            if (threads.isEmpty) Text(l.empty),
            ...threads.map(
              (t) => Card(
                child: ListTile(
                  leading: const JantokIcon(Icons.chat_bubble_rounded),
                  title: Text('${t['subject']}'),
                  subtitle: Text(
                    '${t['status']} · unread ${t['customerUnreadCount'] ?? 0}',
                  ),
                  onTap: () => _push(
                    context,
                    SupportThreadScreen(
                      threadId: '${t['id']}',
                      title: '${t['subject']}',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SupportThreadScreen extends ConsumerStatefulWidget {
  const SupportThreadScreen({
    super.key,
    required this.threadId,
    required this.title,
  });
  final String threadId, title;
  @override
  ConsumerState<SupportThreadScreen> createState() =>
      _SupportThreadScreenState();
}

class _SupportThreadScreenState extends ApiPageState<SupportThreadScreen> {
  List<dynamic> messages = [];
  final text = TextEditingController();
  XFile? photo;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    try {
      final v = await ref
          .read(legacy.apiProvider)
          .callList('GET', '/support/threads/${widget.threadId}/messages');
      await ref
          .read(legacy.apiProvider)
          .call('POST', '/support/threads/${widget.threadId}/read');
      if (mounted) {
        setState(() {
          messages = v;
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      fail(e);
    }
  }

  Future<void> send() async {
    final body = text.text.trim();
    if (body.isEmpty) return;
    final attachment = photo == null
        ? null
        : await ref.read(legacy.apiProvider).uploadSupportPhoto(photo!);
    text.clear();
    photo = null;
    await ref
        .read(legacy.apiProvider)
        .call(
          'POST',
          '/support/threads/${widget.threadId}/messages',
          body: {
            'body': body,
            'clientMessageId':
                'mobile-${DateTime.now().microsecondsSinceEpoch}',
            'attachments': attachment == null ? [] : [attachment],
          },
        );
    await load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: AsyncStateView(
      loading: loading,
      error: error,
      onRetry: load,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(JantokSpace.lg),
              children: messages
                  .map(
                    (m) => Align(
                      alignment: m['senderType'] == 'CUSTOMER'
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(JantokSpace.sm),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${m['body']}'),
                              if ((m['attachments'] as List<dynamic>? ?? [])
                                  .isNotEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(top: JantokSpace.xs),
                                  child: JantokIcon(Icons.image_rounded),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(JantokSpace.sm),
              child: Row(
                children: [
                  IconButton(
                    tooltip: AppLocalizations.of(context).attachPhoto,
                    onPressed: () async {
                      final selected = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 85,
                      );
                      if (selected != null && mounted) {
                        setState(() => photo = selected);
                      }
                    },
                    icon: JantokIcon(
                      photo == null
                          ? Icons.add_photo_alternate_rounded
                          : Icons.image,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: text,
                      decoration: const InputDecoration(
                        hintText: 'Message / Хабарлама / Сообщение',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: send,
                    icon: const JantokIcon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key});
  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ApiPageState<ReviewsScreen> {
  List<dynamic> reviews = [];
  List<Map<String, dynamic>> deliveredLines = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    try {
      final api = ref.read(legacy.apiProvider);
      final values = await Future.wait([
        api.callList('GET', '/reviews'),
        api.call('GET', '/subscriptions/current'),
      ]);
      final subscription = values[1] as Map<String, dynamic>;
      final orders = subscription['dailyOrders'] as List<dynamic>? ?? const [];
      final lines = <Map<String, dynamic>>[];
      for (final rawOrder in orders) {
        final order = rawOrder as Map<String, dynamic>;
        if (order['status'] != 'DELIVERED') continue;
        for (final rawLine in order['lines'] as List<dynamic>? ?? const []) {
          final line = rawLine as Map<String, dynamic>;
          lines.add({...line, 'serviceDate': order['serviceDate']});
        }
      }
      if (mounted) {
        setState(() {
          reviews = values[0] as List<dynamic>;
          deliveredLines = lines;
          loading = false;
        });
      }
    } catch (e) {
      fail(e);
    }
  }

  Future<void> remove(String id) async {
    await ref.read(legacy.apiProvider).call('DELETE', '/reviews/$id');
    await load();
  }

  Future<void> createReview() async {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    if (deliveredLines.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.noDeliveredMeals)));
      return;
    }
    var selected = deliveredLines.first;
    var rating = 5;
    final comment = TextEditingController();
    final confirmed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l.createReview),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: '${selected['id']}',
                decoration: InputDecoration(labelText: l.mealDetails),
                items: deliveredLines.map((line) {
                  final meal = line['mealSnapshot'] as Map<String, dynamic>;
                  return DropdownMenuItem(
                    value: '${line['id']}',
                    child: Text('${meal['code']} · ${line['serviceDate']}'),
                  );
                }).toList(),
                onChanged: (id) => setDialogState(
                  () => selected = deliveredLines.firstWhere(
                    (line) => '${line['id']}' == id,
                  ),
                ),
              ),
              const SizedBox(height: JantokSpace.sm),
              DropdownButtonFormField<int>(
                initialValue: rating,
                decoration: InputDecoration(labelText: l.rating),
                items: [5, 4, 3, 2, 1]
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text('$value ★'),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setDialogState(() => rating = value ?? 5),
              ),
              const SizedBox(height: JantokSpace.sm),
              TextField(
                controller: comment,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: l.comment),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.save),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final meal = selected['mealSnapshot'] as Map<String, dynamic>;
    beginLoad();
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'POST',
            '/meals/${meal['id']}/reviews',
            body: {
              'dailyOrderLineId': selected['id'],
              'rating': rating,
              if (comment.text.trim().isNotEmpty)
                'comment': comment.text.trim(),
              'locale': locale,
            },
          );
      await load();
    } catch (caught) {
      fail(caught);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.myReviews)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createReview,
        icon: const JantokIcon(Icons.rate_review_rounded),
        label: Text(l.createReview),
      ),
      body: AsyncStateView(
        loading: loading,
        error: error,
        onRetry: load,
        child: ListView(
          padding: const EdgeInsets.all(JantokSpace.lg),
          children: [
            if (reviews.isEmpty) Text(l.empty),
            ...reviews.map(
              (r) => Card(
                child: ListTile(
                  title: Text('${r['rating']} ★ · ${r['mealName']}'),
                  subtitle: Text('${r['comment'] ?? ''}'),
                  trailing: IconButton(
                    onPressed: () => remove('${r['id']}'),
                    icon: const JantokIcon(Icons.delete_rounded),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({super.key});
  @override
  ConsumerState<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends ApiPageState<SessionsScreen> {
  List<dynamic> sessions = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    try {
      final v = await ref
          .read(legacy.apiProvider)
          .callList('GET', '/auth/sessions');
      if (mounted) {
        setState(() {
          sessions = v;
          loading = false;
        });
      }
    } catch (e) {
      fail(e);
    }
  }

  Future<void> revoke(String id) async {
    await ref.read(legacy.apiProvider).call('DELETE', '/auth/sessions/$id');
    await load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).sessions)),
    body: AsyncStateView(
      loading: loading,
      error: error,
      onRetry: load,
      child: ListView(
        children: sessions
            .map(
              (s) => ListTile(
                leading: const JantokIcon(Icons.phone_android),
                title: Text('${s['deviceName'] ?? 'Device'}'),
                subtitle: Text('${s['lastSeenAt']}'),
                trailing: IconButton(
                  onPressed: () => revoke('${s['id']}'),
                  icon: const JantokIcon(Icons.logout),
                ),
              ),
            )
            .toList(),
      ),
    ),
  );
}

class _NavTile extends StatelessWidget {
  const _NavTile(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: JantokTapTarget(
      hoverDuration: const Duration(milliseconds: 180),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 65,
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: JantokColors.sageLight,
              child: JantokIcon(icon, color: JantokColors.forest, size: 21),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: JantokColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const JantokIcon(Icons.chevron_right, color: JantokColors.muted),
          ],
        ),
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 112),
    padding: const EdgeInsets.all(JantokSpace.sm),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(JantokRadius.field),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => JantokSurface(
    child: Row(
      children: [
        JantokIconBadge(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}

class _MealMetric extends StatelessWidget {
  const _MealMetric({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width - (JantokSpace.xl * 2),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: JantokColors.cream,
      borderRadius: BorderRadius.circular(JantokRadius.pill),
      border: Border.all(color: JantokColors.sageLight),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        JantokIcon(icon, size: 17, color: JantokColors.forest),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: JantokSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: JantokSpace.xs),
        ...children,
      ],
    ),
  );
}

Future<T?> _push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));
String _translated(dynamic raw, String locale, String fallback) {
  final items = raw is List
      ? raw.cast<Map<String, dynamic>>()
      : <Map<String, dynamic>>[];
  Map<String, dynamic>? match = items
      .where((t) => t['locale'] == locale)
      .firstOrNull;
  match ??= items.where((t) => t['locale'] == 'kk').firstOrNull;
  match ??= items.where((t) => t['locale'] == 'ru').firstOrNull;
  return '${match?['name'] ?? fallback}';
}

String _mealType(BuildContext context, String value) {
  final l = AppLocalizations.of(context);
  return switch (value) {
    'BREAKFAST' => l.breakfast,
    'LUNCH' => l.lunch,
    'DINNER' => l.dinner,
    _ => value,
  };
}

String _bonusReason(BuildContext context, Map row) {
  final reason = '${row['reason'] ?? row['type'] ?? ''}'.toLowerCase();
  if (reason.contains('refund') || reason.contains('adjust')) {
    return flowText(
      context,
      'Перерасчёт после возврата',
      'Қайтарымнан кейінгі қайта есептеу',
      'Adjustment after refund',
    );
  }
  if (reason.contains('cashback')) {
    return flowText(
      context,
      'Кешбэк за оплату',
      'Төлем үшін кешбэк',
      'Payment cashback',
    );
  }
  if (reason.contains('released') || reason.contains('release')) {
    return flowText(
      context,
      'Бонусы возвращены из резерва',
      'Бонустар резервтен қайтарылды',
      'Reserved bonuses released',
    );
  }
  if (reason.contains('reserv')) {
    return flowText(
      context,
      'Резерв бонусов на покупку',
      'Сатып алуға бонус резерві',
      'Bonuses reserved for purchase',
    );
  }
  if (reason.contains('referral') || reason.contains('reward')) {
    return flowText(
      context,
      'Бонус за приглашение',
      'Шақыру үшін бонус',
      'Invitation reward',
    );
  }
  if (reason.contains('promo')) {
    return flowText(
      context,
      'Бонус по промокоду',
      'Промокод бойынша бонус',
      'Promo code bonus',
    );
  }
  if (reason.contains('payment') ||
      reason.contains('used') ||
      reason.contains('consumed')) {
    return flowText(
      context,
      'Оплачено бонусами',
      'Бонустармен төленді',
      'Paid with bonuses',
    );
  }
  return flowText(
    context,
    'Операция с бонусами',
    'Бонус операциясы',
    'Bonus transaction',
  );
}
