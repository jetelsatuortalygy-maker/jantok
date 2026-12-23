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
import 'delivery_status_card.dart';
import 'meal_card.dart';
import 'meal_plan_screens.dart';
import 'guest_screens.dart';
import 'legal_links.dart';
import 'public_catalog_screen.dart'
    show DailyPriceNote, PublicMenuScreen, publicCatalogProvider;
import 'ration.dart';
import 'ration_flow.dart';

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

/// Slot minutes are relative to the service date; negative means the food
/// arrives in the evening, for the next day.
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
    state = AsyncData(Locale(code));
    await ref.read(legacy.storageProvider).write(key: 'locale', value: code);
    if (ref.read(legacy.authProvider).value != true) return;
    try {
      // Messages from the server come in the same language.
      await ref
          .read(legacy.apiProvider)
          .call('PATCH', '/profile', body: {'locale': code});
    } catch (_) {
      // The app itself has already switched.
    }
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
      title: 'JanTok',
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
    if (onboarding.isLoading || (auth.isLoading && !auth.hasValue)) {
      return const SplashScreen();
    }
    if (onboarding.value != true) return const OnboardingScreen();
    return auth.value == true
        ? const SetupGate()
        : const MainShell(key: ValueKey('guest'), guest: true);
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
        showSelectedIcon: false,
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
  const CompactLanguagePicker({super.key, this.labelled = false});

  /// Show the name of the current language next to the icon.
  final bool labelled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final selected = Localizations.localeOf(context).languageCode;
    final labels = {'kk': l.kazakh, 'ru': l.russian, 'en': l.english};
    return PopupMenuButton<String>(
      tooltip: l.language,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(16),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: labelled ? null : const JantokIcon(Icons.language),
      initialValue: selected,
      onSelected: (value) => ref.read(localeProvider.notifier).select(value),
      itemBuilder: (_) => [
        for (final entry in labels.entries)
          PopupMenuItem<String>(
            value: entry.key,
            child: Row(
              children: [
                Expanded(child: Text(entry.value)),
                if (entry.key == selected) ...[
                  const SizedBox(width: JantokSpace.sm),
                  const JantokIcon(Icons.check, size: 18),
                ],
              ],
            ),
          ),
      ],
      child: !labelled
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const JantokIcon(Icons.language),
                  const SizedBox(width: 14),
                  Text(
                    labels[selected] ?? selected,
                    style: JantokType.action.copyWith(
                      fontSize: 15,
                      color: JantokColors.muted,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class LoginScreen extends NewAuthScreen {
  const LoginScreen({super.key, super.register});
}

enum ShellTab { home, menu, ration, delivery, profile }

/// Tab the app opens after sign-in. Registration asks for the profile, where
/// the subscription is paid.
final startTabProvider = NotifierProvider<StartTab, ShellTab>(StartTab.new);

class StartTab extends Notifier<ShellTab> {
  @override
  ShellTab build() => ShellTab.home;
  void set(ShellTab value) => state = value;
}

/// Navigation around all pages: at the bottom on a phone, on the left on a
/// tablet and a computer.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, this.initialScreen, this.guest = false});
  final Widget? initialScreen;
  final bool guest;

  /// Opens [tab] from any page inside the shell. Returns false outside of it.
  static bool select(BuildContext context, ShellTab tab) {
    final shell = context.findAncestorStateOfType<_MainShellState>();
    if (shell == null || !shell.tabs.contains(tab)) return false;
    shell.selectTab(tab);
    return true;
  }

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late ShellTab current = widget.guest
      ? ShellTab.home
      : ref.read(startTabProvider);
  final navigatorKey = GlobalKey<NavigatorState>();

  List<ShellTab> get tabs => [
    ShellTab.home,
    ShellTab.menu,
    widget.guest ? ShellTab.ration : ShellTab.delivery,
    ShellTab.profile,
  ];

  Widget page(ShellTab tab) => switch (tab) {
    ShellTab.home =>
      widget.guest ? const GuestHomeScreen() : const HomeScreen(),
    ShellTab.menu =>
      widget.guest ? const PublicMenuScreen() : const MenuScreen(),
    ShellTab.ration => const GuestRationScreen(),
    ShellTab.delivery => const CenteredPage(child: DeliveryScreen()),
    ShellTab.profile =>
      widget.guest ? const GuestProfileScreen() : const ProfileScreen(),
  };

  void selectTab(ShellTab next) {
    setState(() => current = next);
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => page(next)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final wide = width >= JantokBreakpoint.tablet;
    final side = !wide
        ? 0.0
        : (width >= JantokBreakpoint.desktop ? 248.0 : 104.0);
    final items = [
      for (final (index, tab) in tabs.indexed)
        _NavItem(
          key: ValueKey('main-nav-$index'),
          icon: switch (tab) {
            ShellTab.home => Icons.home_rounded,
            ShellTab.menu => Icons.restaurant_rounded,
            ShellTab.ration => Icons.assignment_turned_in_rounded,
            ShellTab.delivery => Icons.local_shipping_rounded,
            ShellTab.profile => Icons.person_rounded,
          },
          label: switch (tab) {
            ShellTab.home => l.home,
            ShellTab.menu => l.menu,
            ShellTab.ration => flowText(context, 'Рацион', 'Рацион', 'Plan'),
            ShellTab.delivery => l.delivery,
            ShellTab.profile => l.profile,
          },
          selected: current == tab,
          inline: side > 200,
          onTap: () => selectTab(tab),
        ),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) navigatorKey.currentState?.maybePop();
      },
      child: Scaffold(
        body: Row(
          children: [
            if (wide) _SideBar(width: side, items: items),
            Expanded(
              child: MediaQuery(
                // Pages lay themselves out by the room that is left for them.
                data: media.copyWith(
                  size: Size(width - side, media.size.height),
                ),
                // Its own semantics boundary: a route hides whatever was painted
                // before it from screen readers, and that is the side bar.
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: Navigator(
                    key: navigatorKey,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => widget.initialScreen ?? page(current),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Material(
                    color: JantokColors.cream,
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: SizedBox(
                        height: 64,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final item in items) Expanded(child: item),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({required this.width, required this.items});
  final double width;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final roomy = width > 200;
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: JantokColors.cream,
        border: Border(right: BorderSide(color: JantokColors.border)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: roomy ? 16 : 10,
            vertical: 24,
          ),
          child: Column(
            crossAxisAlignment: roomy
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              if (roomy)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: JantokWordmark(compact: true),
                )
              else
                const JantokLogoMark(size: 40),
              const SizedBox(height: 28),
              for (final item in items) ...[item, const SizedBox(height: 6)],
              const Spacer(),
              if (roomy)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: CompactLanguagePicker(labelled: true),
                )
              else
                const CompactLanguagePicker(),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.inline,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected, inline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? JantokColors.forest : JantokColors.muted;
    final radius = BorderRadius.circular(inline ? 16 : 20);
    final glyph = JantokIcon(icon, size: 24, color: color);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: inline ? 52 : 64,
        decoration: BoxDecoration(
          color: selected ? JantokColors.sageLight : Colors.transparent,
          borderRadius: radius,
        ),
        child: Material(
          color: Colors.transparent,
          child: JantokTapTarget(
            borderRadius: radius,
            onTap: onTap,
            child: inline
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        glyph,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JantokType.action.copyWith(
                              fontSize: 15,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      glyph,
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            style: JantokType.caption.copyWith(
                              color: color,
                              height: 1.1,
                            ),
                          ),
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

/// Keeps a page that knows nothing about wide windows readable in them.
class CenteredPage extends StatelessWidget {
  const CenteredPage({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: JantokWidth.form),
      child: child,
    ),
  );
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
      final fulfillment = currentFulfillment(subscription);
      if (fulfillment == null) {
        if (mounted) {
          setState(() {
            noDelivery = true;
            loading = false;
          });
        }
        return;
      }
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
    final etaText = etaClock(eta?['eta']);
    final stage = deliveryStage(status);
    final labels = switch (locale) {
      'ru' => ['Готовится', 'Курьер вызван', 'Курьер в пути', 'Доставлено'],
      'en' => ['Preparing', 'Courier called', 'On the way', 'Delivered'],
      _ => ['Дайындалуда', 'Курьер шақырылды', 'Курьер жолда', 'Жеткізілді'],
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
                  _EmptyCard(
                    icon: Icons.local_shipping_rounded,
                    text: flowText(
                      context,
                      'В день доставки здесь появится курьер. Еду на завтра привозим каждый вечер.',
                      'Жеткізу күні курьер осы жерде көрінеді. Ертеңгі асты күн сайын кешке әкелеміз.',
                      'Your courier shows up here on delivery day. We bring tomorrow’s food every evening.',
                    ),
                  )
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
                              etaText == null
                                  ? deliveryStatusText(context, status)
                                  : '${deliveryStatusText(context, status)} · $etaText',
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
                        if (stage == null)
                          Text(deliveryStatusText(context, status))
                        else
                          for (var i = 0; i < labels.length; i++)
                            _DeliveryStep(
                              label: labels[i],
                              complete: i <= stage,
                              current: i == stage,
                              last: i == labels.length - 1,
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
    return Scaffold(
      appBar: AppBar(title: const Text('JanTok Club')),
      body: SafeArea(
        bottom: false,
        child: AsyncStateView(
          loading: loading,
          error: error,
          onRetry: load,
          child: RefreshIndicator(
            onRefresh: load,
            child: ListView(
              padding: pagePadding(context, maxWidth: JantokWidth.form, top: 8),
              children: [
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
                                  'JanTok CLUB',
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

/// Name, phone and photo version of the signed-in person.
final profileProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.read(legacy.apiProvider).call('GET', '/profile'),
  retry: (_, _) => null,
);

final avatarProvider = FutureProvider.autoDispose.family<Uint8List?, String>(
  (ref, version) => ref.read(legacy.apiProvider).bytes('/profile/avatar'),
  retry: (_, _) => null,
);

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ApiPageState<ProfileScreen> {
  Map<String, dynamic>? household, preferences, subscription, club;
  bool savingPhoto = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Future<void> load() async {
    if (!loading) beginLoad();
    ref.invalidate(profileProvider);
    try {
      final api = ref.read(legacy.apiProvider);
      Future<Map<String, dynamic>?> optional(String path) async {
        try {
          final value = await api.callObject('GET', path);
          return value is Map<String, dynamic> && value.isNotEmpty
              ? value
              : null;
        } catch (_) {
          return null;
        }
      }

      final values = await Future.wait([
        api.call('GET', '/household'),
        optional('/support/notification-preferences'),
        optional('/subscriptions/current'),
        optional('/loyalty/club'),
      ]);
      if (mounted) {
        setState(() {
          household = values[0];
          preferences = values[1];
          subscription = values[2];
          club = values[3];
          loading = false;
        });
      }
    } catch (caught) {
      fail(caught);
    }
  }

  void tell(Object message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(flowError(context, message))));
  }

  Future<void> updatePreference(String key, bool value) async {
    final before = preferences;
    final next = {
      ...?preferences,
      key: value,
      'locale': Localizations.localeOf(context).languageCode,
    };
    setState(() => preferences = next);
    try {
      final saved = await ref
          .read(legacy.apiProvider)
          .call('PATCH', '/support/notification-preferences', body: next);
      if (mounted) setState(() => preferences = saved);
    } catch (caught) {
      if (mounted) setState(() => preferences = before);
      tell(caught);
    }
  }

  Future<void> changePhoto({required bool hasPhoto}) async {
    var source = 'choose';
    if (hasPhoto) {
      final picked = await showModalBottomSheet<String>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const JantokIcon(Icons.photo_library_rounded),
                  title: Text(
                    flowText(
                      sheet,
                      'Выбрать другое фото',
                      'Басқа фото таңдау',
                      'Choose another photo',
                    ),
                  ),
                  onTap: () => Navigator.pop(sheet, 'choose'),
                ),
                ListTile(
                  leading: const JantokIcon(
                    Icons.delete_rounded,
                    color: JantokColors.danger,
                  ),
                  title: Text(
                    flowText(
                      sheet,
                      'Удалить фото',
                      'Фотоны жою',
                      'Remove photo',
                    ),
                  ),
                  onTap: () => Navigator.pop(sheet, 'remove'),
                ),
              ],
            ),
          ),
        ),
      );
      if (picked == null) return;
      source = picked;
    }
    final api = ref.read(legacy.apiProvider);
    try {
      if (source == 'remove') {
        await api.call('DELETE', '/profile/avatar');
      } else {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 88,
        );
        if (file == null || !mounted) return;
        setState(() => savingPhoto = true);
        await api.uploadPhoto('/profile/avatar', file);
      }
      ref.invalidate(profileProvider);
    } catch (caught) {
      tell(caught);
    } finally {
      if (mounted) setState(() => savingPhoto = false);
    }
  }

  Future<void> editName(Map<String, dynamic> profile) async {
    final first = TextEditingController(text: '${profile['firstName'] ?? ''}');
    final last = TextEditingController(text: '${profile['lastName'] ?? ''}');
    final confirmed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          flowText(
            dialog,
            'Личные данные',
            'Жеке деректер',
            'Personal details',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: first,
              decoration: InputDecoration(
                labelText: flowText(dialog, 'Имя', 'Аты', 'First name'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: last,
              decoration: InputDecoration(
                labelText: flowText(dialog, 'Фамилия', 'Тегі', 'Last name'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(AppLocalizations.of(dialog).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialog,
              first.text.trim().isNotEmpty && last.text.trim().isNotEmpty,
            ),
            child: Text(AppLocalizations.of(dialog).save),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(legacy.apiProvider)
          .call(
            'PATCH',
            '/profile',
            body: {
              'firstName': first.text.trim(),
              'lastName': last.text.trim(),
            },
          );
      ref.invalidate(profileProvider);
    } catch (caught) {
      tell(caught);
    }
  }

  Future<void> open(Widget screen) async {
    await _push<void>(context, screen);
    if (mounted) await load();
  }

  Future<void> logout() async {
    await ref.read(rationProvider.notifier).clear();
    // The device forgets the account even when the server is unreachable.
    await ref
        .read(legacy.authProvider.notifier)
        .logout()
        .catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final profile =
        ref.watch(profileProvider).value ?? const <String, dynamic>{};
    final whatsapp = ref.watch(supportWhatsappProvider).value;
    final member = (household?['members'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .firstOrNull;
    final addresses = household?['addresses'] as List? ?? const [];
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileHeader(
          profile: profile,
          name: '${profile['firstName'] ?? member?['firstName'] ?? ''}',
          days: (subscription?['summary'] as Map?)?['remainingDays'],
          bonuses: (club?['wallet'] as Map?)?['availableKzt'],
          saving: savingPhoto,
          onPhoto: () =>
              changePhoto(hasPhoto: profile['avatarVersion'] != null),
          onEdit: () => editName(profile),
        ),
        const SizedBox(height: 16),
        SubscriptionCard(
          member: member,
          subscription: subscription,
          onOpen: open,
        ),
        DeliveryStatusCard(
          onOpen: () => MainShell.select(context, ShellTab.delivery),
        ),
      ],
    );
    final sections = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuCard(
          title: flowText(context, 'Питание', 'Тамақтану', 'Meals'),
          items: [
            MenuItem(
              Icons.assignment_rounded,
              flowText(
                context,
                'Моя анкета и аллергии',
                'Сауалнамам мен аллергиям',
                'My answers and allergies',
              ),
              () => open(const RationFlow()),
            ),
            MenuItem(
              Icons.location_on_rounded,
              l.addresses,
              () => open(const AddressBookScreen()),
              trailing: '${addresses.length}',
            ),
            if (subscription != null)
              MenuItem(
                Icons.add_shopping_cart_rounded,
                flowText(context, 'Дополнения', 'Қосымшалар', 'Extras'),
                () => open(const AddonsScreen()),
              ),
            MenuItem(
              Icons.payments_rounded,
              l.payments,
              () => open(const PaymentsScreen()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        MenuCard(
          title: flowText(
            context,
            'Бонусы и отзывы',
            'Бонустар мен пікірлер',
            'Bonuses and reviews',
          ),
          items: [
            MenuItem(
              Icons.star_rounded,
              'JanTok Club',
              () => open(const ClubDashboardScreen()),
            ),
            MenuItem(
              Icons.rate_review_rounded,
              l.myReviews,
              () => open(const ReviewsScreen()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        MenuCard(
          title: flowText(context, 'Помощь', 'Көмек', 'Help'),
          items: [
            if (whatsapp != null)
              MenuItem(
                Icons.chat_rounded,
                l.whatsappSupport,
                () => openWhatsappSupport(whatsapp),
              ),
            MenuItem(
              Icons.support_agent,
              l.support,
              () => open(const SupportScreen()),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const LanguageCard(),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                title: Text(l.serviceNotifications),
                value: preferences?['servicePushEnabled'] == true,
                onChanged: (value) =>
                    updatePreference('servicePushEnabled', value),
              ),
              SwitchListTile(
                title: Text(l.marketingNotifications),
                value: preferences?['marketingPushEnabled'] == true,
                onChanged: (value) =>
                    updatePreference('marketingPushEnabled', value),
              ),
              MenuItem(
                Icons.devices,
                l.sessions,
                () => open(const SessionsScreen()),
              ).build(context),
            ],
          ),
        ),
        const SizedBox(height: 16),
        MenuCard(
          title: flowText(context, 'Документы', 'Құжаттар', 'Documents'),
          items: [
            for (final page in legalPages.entries)
              MenuItem(
                Icons.description_rounded,
                page.value.of(context),
                () => openLegal(context, page.key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: logout,
          icon: const JantokIcon(Icons.logout),
          label: Text(l.logout),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _confirmDeleteAccount,
          style: TextButton.styleFrom(
            foregroundColor: JantokColors.danger,
            overlayColor: JantokColors.danger,
          ),
          icon: const JantokIcon(
            Icons.delete_forever_rounded,
            color: JantokColors.danger,
          ),
          label: Text(l.deleteAccount),
        ),
      ],
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncStateView(
          loading: loading && household == null,
          error: error,
          onRetry: load,
          child: RefreshIndicator(
            onRefresh: load,
            child: ListView(
              padding: pagePadding(
                context,
                maxWidth: wide ? 1040 : JantokWidth.form,
                top: 20,
              ),
              children: [
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: header),
                      const SizedBox(width: 24),
                      Expanded(flex: 6, child: sections),
                    ],
                  )
                else ...[
                  header,
                  const SizedBox(height: 16),
                  sections,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l.deleteAccountTitle),
        content: Text(l.deleteAccountBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: JantokColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l.deleteAccountConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final api = ref.read(legacy.apiProvider);
    try {
      await api.call('DELETE', '/auth/account');
    } catch (caught) {
      tell(
        caught is ApiException && caught.code == 'ACTIVE_SUBSCRIPTION_EXISTS'
            ? const UiText(
                'Сначала отмените подписку или напишите в поддержку: у вас есть активная подписка.',
                'Сізде белсенді жазылым бар. Алдымен оны тоқтатыңыз немесе қолдауға жазыңыз.',
                'You have an active subscription. Cancel it first or write to support.',
              )
            : caught,
      );
      return;
    }
    await api.clear();
    await ref.read(rationProvider.notifier).clear();
    ref.invalidate(legacy.authProvider);
  }
}

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({
    required this.profile,
    required this.name,
    required this.days,
    required this.bonuses,
    required this.saving,
    required this.onPhoto,
    required this.onEdit,
  });
  final Map<String, dynamic> profile;
  final String name;
  final Object? days, bonuses;
  final bool saving;
  final VoidCallback onPhoto, onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = profile['avatarVersion'];
    final photo = version == null
        ? null
        : ref.watch(avatarProvider('$version')).value;
    final fullName = [
      name,
      if (profile['lastName'] != null) '${profile['lastName']}',
    ].join(' ').trim();
    return Container(
      padding: const EdgeInsets.all(20),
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
          Row(
            children: [
              Semantics(
                button: true,
                label: flowText(
                  context,
                  'Изменить фото профиля',
                  'Профиль фотосын өзгерту',
                  'Change the profile photo',
                ),
                child: SizedBox.square(
                  dimension: 88,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Material(
                          color: JantokColors.sageLight,
                          shape: const CircleBorder(
                            side: BorderSide(color: Colors.white, width: 3),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: saving ? null : onPhoto,
                            child: saving
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : photo != null
                                ? Ink.image(
                                    image: MemoryImage(photo),
                                    fit: BoxFit.cover,
                                  )
                                : Center(
                                    child: Text(
                                      name.isEmpty
                                          ? 'J'
                                          : name.characters.first.toUpperCase(),
                                      style: JantokType.screen.copyWith(
                                        fontSize: 32,
                                        color: JantokColors.forest,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: Colors.white,
                            child: JantokIcon(
                              Icons.photo_camera_rounded,
                              size: 16,
                              color: JantokColors.forest,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isEmpty ? 'JanTok' : fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: JantokType.section.copyWith(color: Colors.white),
                    ),
                    if (profile['phone'] != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${profile['phone']}',
                        style: JantokType.body.copyWith(
                          color: JantokColors.paleInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onEdit,
                style: IconButton.styleFrom(overlayColor: Colors.white),
                tooltip: flowText(context, 'Изменить', 'Өзгерту', 'Edit'),
                icon: const JantokIcon(Icons.edit_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (index, stat) in [
                (
                  '${days ?? 0}',
                  flowText(
                    context,
                    'дней питания осталось',
                    'күндік тамақ қалды',
                    'meal days left',
                  ),
                ),
                (
                  '${bonuses ?? 0}',
                  flowText(context, 'бонусов', 'бонус', 'bonuses'),
                ),
              ].indexed) ...[
                if (index > 0) const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(JantokRadius.field),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.$1,
                          style: JantokType.section.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          stat.$2,
                          style: JantokType.caption.copyWith(
                            color: JantokColors.paleInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// What to do next about the subscription: build a plan, pay, or look at it.
class SubscriptionCard extends ConsumerWidget {
  const SubscriptionCard({
    super.key,
    required this.member,
    required this.subscription,
    required this.onOpen,
  });
  final Map<String, dynamic>? member, subscription;
  final ValueChanged<Widget> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planned = member?['profile']?['questionnaireCompletedAt'] != null;
    final catalog = ref
        .watch(
          publicCatalogProvider(Localizations.localeOf(context).languageCode),
        )
        .value;
    final prices = catalog?['prices'] as Map<String, dynamic>?;
    final age = ageOn(member?['birthDate'], DateTime.now());
    final minor = age != null && age < 18;
    final price = prices?[minor ? 'teenMonthlyKzt' : 'adultMonthlyKzt'];
    final days = catalog?['serviceDays'] ?? 30;
    final (title, text, action, screen) = subscription != null
        ? (
            flowText(
              context,
              'Подписка активна',
              'Жазылым белсенді',
              'Subscription is active',
            ),
            flowText(
              context,
              'Пауза, перенос дней и календарь внутри.',
              'Үзіліс, күндерді ауыстыру және күнтізбе ішінде.',
              'Pause, move days and see the calendar inside.',
            ),
            flowText(
              context,
              'Моя подписка',
              'Менің жазылымым',
              'My subscription',
            ),
            const SubscriptionScreen() as Widget,
          )
        : planned
        ? (
            flowText(
              context,
              'Подписка на $days дней',
              '$days күндік жазылым',
              '$days-day subscription',
            ),
            flowText(
              context,
              'Завтрак, обед и ужин каждый день, доставка включена.',
              'Күн сайын таңғы, түскі және кешкі ас, жеткізу кіреді.',
              'Breakfast, lunch and dinner every day, delivery included.',
            ),
            flowText(context, 'Оплатить', 'Төлеу', 'Pay'),
            const CheckoutScreen() as Widget,
          )
        : (
            flowText(
              context,
              'Соберите рацион',
              'Рацион құрастырыңыз',
              'Build your plan',
            ),
            flowText(
              context,
              'Ответьте на семь вопросов, и можно оформлять подписку.',
              'Жеті сұраққа жауап берсеңіз, жазылым рәсімдеуге болады.',
              'Answer seven questions and you can subscribe.',
            ),
            flowText(
              context,
              'Собрать рацион',
              'Рацион құрастыру',
              'Build my plan',
            ),
            const RationFlow() as Widget,
          );
    return JantokSurface(
      color: JantokColors.goldLight,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: JantokType.card),
          if (subscription == null && planned && price != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                formatKzt(price),
                style: JantokType.screen.copyWith(
                  fontSize: 30,
                  color: JantokColors.forest,
                ),
              ),
            ),
          if (subscription == null && planned)
            DailyPriceNote(prices: prices, minor: minor),
          const SizedBox(height: 4),
          Text(
            text,
            style: JantokType.body.copyWith(color: JantokColors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => onOpen(screen), child: Text(action)),
        ],
      ),
    );
  }
}

/// One row of a [MenuCard].
class MenuItem {
  const MenuItem(this.icon, this.label, this.onTap, {this.trailing});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailing;

  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: CircleAvatar(
      radius: 20,
      backgroundColor: JantokColors.sageLight,
      child: JantokIcon(icon, color: JantokColors.forest, size: 20),
    ),
    title: Text(label, style: JantokType.action.copyWith(fontSize: 15)),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailing != null)
          Text(
            trailing!,
            style: JantokType.body.copyWith(color: JantokColors.muted),
          ),
        const JantokIcon(Icons.chevron_right, color: JantokColors.muted),
      ],
    ),
  );
}

/// Links to other pages grouped in one card.
class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.items, this.title});
  final String? title;
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title!, style: JantokType.card),
        ),
      Card(
        margin: EdgeInsets.zero,
        child: Column(
          children: [for (final item in items) item.build(context)],
        ),
      ),
    ],
  );
}

class LanguageCard extends StatelessWidget {
  const LanguageCard({super.key});
  @override
  Widget build(BuildContext context) => JantokSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppLocalizations.of(context).language, style: JantokType.action),
        const SizedBox(height: 12),
        const LanguagePicker(),
      ],
    ),
  );
}

class SubscriptionScreen extends SubscriptionCalendarScreen {
  const SubscriptionScreen({super.key});
}

class CheckoutScreen extends SubscriptionCheckoutScreen {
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
            padding: pagePadding(context, maxWidth: JantokWidth.form, top: 8),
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

class AddonsScreen extends AddonsCatalogScreen {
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
          padding: pagePadding(
            context,
            maxWidth: JantokWidth.form,
            top: 8,
            bottom: 96,
          ),
          children: [
            if (threads.isEmpty) Text(l.empty),
            ...threads.map(
              (t) => Card(
                child: ListTile(
                  leading: const JantokIcon(Icons.chat_bubble_rounded),
                  title: Text('${t['subject']}'),
                  subtitle: Text(
                    [
                      supportStatus(context, '${t['status']}'),
                      if ((t['customerUnreadCount'] as num? ?? 0) > 0)
                        flowText(
                          context,
                          'новых: ${t['customerUnreadCount']}',
                          'жаңа: ${t['customerUnreadCount']}',
                          '${t['customerUnreadCount']} new',
                        ),
                    ].join(' · '),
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
              padding: pagePadding(context, maxWidth: 760, top: 8),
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
                      decoration: InputDecoration(
                        hintText: flowText(
                          context,
                          'Сообщение',
                          'Хабарлама',
                          'Message',
                        ),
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
                isExpanded: true,
                borderRadius: BorderRadius.circular(16),
                initialValue: '${selected['id']}',
                decoration: InputDecoration(labelText: l.mealDetails),
                items: deliveredLines.map((line) {
                  final meal = line['mealSnapshot'] as Map<String, dynamic>;
                  return DropdownMenuItem(
                    value: '${line['id']}',
                    child: Text(
                      '${MealView.of(context, meal).name} · ${shortDate(context, line['serviceDate'])}',
                      overflow: TextOverflow.ellipsis,
                    ),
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
                borderRadius: BorderRadius.circular(16),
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
          padding: pagePadding(
            context,
            maxWidth: JantokWidth.form,
            top: 8,
            bottom: 96,
          ),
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
                title: Text(
                  '${s['deviceName'] ?? flowText(context, 'Устройство', 'Құрылғы', 'Device')}',
                ),
                subtitle: Text(
                  flowText(
                    context,
                    'Был вход ${shortDate(context, s['lastSeenAt'], 'd MMMM, HH:mm')}',
                    'Соңғы кіру: ${shortDate(context, s['lastSeenAt'], 'd MMMM, HH:mm')}',
                    'Last seen ${shortDate(context, s['lastSeenAt'], 'd MMMM, HH:mm')}',
                  ),
                ),
                trailing: IconButton(
                  tooltip: AppLocalizations.of(context).logout,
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

Future<T?> _push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));
String supportStatus(BuildContext context, String status) => switch (status) {
  'RESOLVED' || 'CLOSED' => flowText(context, 'Решено', 'Шешілді', 'Resolved'),
  'WAITING_FOR_CUSTOMER' => flowText(
    context,
    'Ждём ваш ответ',
    'Жауабыңызды күтеміз',
    'Waiting for your reply',
  ),
  _ => flowText(context, 'В работе', 'Қаралуда', 'In progress'),
};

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
