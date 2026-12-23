import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart' as legacy;
import 'design_system.dart';
import 'meal_card.dart';
import 'texts.dart';

/// Public catalog (prices, programs, sample meals), no sign-in required.
final publicCatalogProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
      (ref, locale) => ref
          .read(legacy.apiProvider)
          .call(
            'GET',
            '/public/catalog?locale=${Uri.encodeQueryComponent(locale)}',
            authenticated: false,
          ),
      // The page has its own Retry button.
      retry: (_, _) => null,
    );

List<Map<String, dynamic>> catalogMeals(Map<String, dynamic> catalog) =>
    (catalog['meals'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

/// Loads the public catalog and shows loading and error states around [builder].
class CatalogBuilder extends ConsumerWidget {
  const CatalogBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, Map<String, dynamic> catalog)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = publicCatalogProvider(
      Localizations.localeOf(context).languageCode,
    );
    final catalog = ref.watch(provider);
    return AsyncStateView(
      loading: catalog.isLoading && !catalog.hasValue,
      error: catalog.hasValue ? null : catalog.error,
      onRetry: () => ref.invalidate(provider),
      child: catalog.hasValue
          ? builder(context, catalog.requireValue)
          : const SizedBox.shrink(),
    );
  }
}

/// All dishes by meal type, open to everyone.
class PublicMenuScreen extends StatefulWidget {
  const PublicMenuScreen({super.key});
  @override
  State<PublicMenuScreen> createState() => _PublicMenuScreenState();
}

class _PublicMenuScreenState extends State<PublicMenuScreen> {
  String? type;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: CatalogBuilder(
        builder: (context, catalog) {
          final meals = catalogMeals(catalog);
          final titles = {
            'BREAKFAST': flowText(
              context,
              'Завтраки',
              'Таңғы ас',
              'Breakfasts',
            ),
            'LUNCH': flowText(context, 'Обеды', 'Түскі ас', 'Lunches'),
            'DINNER': flowText(context, 'Ужины', 'Кешкі ас', 'Dinners'),
          };
          return ListView(
            padding: pagePadding(context, top: 24),
            children: [
              Text(
                flowText(context, 'Меню', 'Мәзір', 'Menu'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                flowText(
                  context,
                  'Из этих блюд соберём ваш рацион на каждый день.',
                  'Осы тағамдардан күн сайынғы рационыңызды құрастырамыз.',
                  'Your daily plan is put together from these dishes.',
                ),
                style: JantokType.body.copyWith(color: JantokColors.muted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(flowText(context, 'Все', 'Барлығы', 'All')),
                    selected: type == null,
                    onSelected: (_) => setState(() => type = null),
                  ),
                  for (final entry in titles.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: type == entry.key,
                      onSelected: (_) => setState(() => type = entry.key),
                    ),
                ],
              ),
              for (final entry in titles.entries)
                if (type == null || type == entry.key) ...[
                  const SizedBox(height: 24),
                  Text(
                    entry.value,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  MealGrid(
                    meals: [
                      for (final meal in meals)
                        if (meal['mealType'] == entry.key) meal,
                    ],
                  ),
                ],
            ],
          );
        },
      ),
    ),
  );
}

/// Dishes in 2 columns on a phone, up to 4 on a computer.
class MealGrid extends StatelessWidget {
  const MealGrid({
    super.key,
    required this.meals,
    this.showSlot = false,
    this.maxColumns = 4,
  });
  final List<Map<String, dynamic>> meals;
  final bool showSlot;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => JantokGrid(
    minColumns: MediaQuery.sizeOf(context).width < 340 ? 1 : 2,
    minTileWidth: 190,
    maxColumns: maxColumns,
    spacing: MediaQuery.sizeOf(context).width < JantokBreakpoint.tablet
        ? 12
        : 16,
    children: [
      for (final meal in meals)
        MealCard(
          meal: MealView.of(context, meal),
          showSlot: showSlot,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => MealInfoScreen(meal: meal)),
          ),
        ),
    ],
  );
}

/// Prices for one person: from 18 years and under 18, each for the 30-day
/// subscription and for picked days.
class PriceCards extends StatelessWidget {
  const PriceCards({super.key, required this.catalog});
  final Map<String, dynamic> catalog;

  @override
  Widget build(BuildContext context) {
    final prices = catalog['prices'] as Map<String, dynamic>?;
    if (prices == null) return const SizedBox.shrink();
    final days = catalog['serviceDays'] ?? 30;
    final muted = JantokType.body.copyWith(color: JantokColors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JantokGrid(
          minTileWidth: 260,
          maxColumns: 2,
          spacing: 12,
          children: [
            for (final (title, monthly, daily, color) in [
              (
                flowText(
                  context,
                  'Взрослый, от 18 лет',
                  'Ересек, 18 жастан бастап',
                  'Adult, 18+',
                ),
                prices['adultMonthlyKzt'],
                prices['adultDailyKzt'],
                JantokColors.goldLight,
              ),
              (
                flowText(
                  context,
                  'Ребёнок, до 18 лет',
                  'Бала, 18 жасқа дейін',
                  'Child, under 18',
                ),
                prices['teenMonthlyKzt'],
                prices['minorDailyKzt'],
                JantokColors.sky,
              ),
            ])
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(JantokRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: JantokType.action),
                    const SizedBox(height: 8),
                    Text(
                      formatKzt(monthly),
                      style: JantokType.screen.copyWith(
                        fontSize: 28,
                        color: JantokColors.forest,
                      ),
                    ),
                    Text(
                      flowText(
                        context,
                        'подписка на $days дней',
                        '$days күндік жазылым',
                        '$days-day subscription',
                      ),
                      style: muted,
                    ),
                    if (daily != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        formatKzt(daily),
                        style: JantokType.card.copyWith(
                          color: JantokColors.forest,
                        ),
                      ),
                      Text(
                        flowText(
                          context,
                          'за день, если выбрать дни самому',
                          'күніне, күндерді өзіңіз таңдасаңыз',
                          'a day when you pick the days',
                        ),
                        style: muted,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          flowText(
            context,
            'Завтрак, обед и ужин на одного человека, доставка включена.',
            'Бір адамға таңғы, түскі және кешкі ас, жеткізу кіреді.',
            'Breakfast, lunch and dinner for one person, delivery included.',
          ),
          style: muted,
        ),
      ],
    );
  }
}

/// The per-day price under the subscription price, when the server has one.
class DailyPriceNote extends StatelessWidget {
  const DailyPriceNote({super.key, required this.prices, required this.minor});
  final Map<String, dynamic>? prices;
  final bool minor;

  @override
  Widget build(BuildContext context) {
    final daily = prices?[minor ? 'minorDailyKzt' : 'adultDailyKzt'];
    if (daily == null) return const SizedBox.shrink();
    return Text(
      flowText(
        context,
        'Или ${formatKzt(daily)} за день, если выбрать дни самому.',
        'Немесе күндерді өзіңіз таңдасаңыз, күніне ${formatKzt(daily)}.',
        'Or ${formatKzt(daily)} a day when you pick the days.',
      ),
      style: JantokType.body.copyWith(color: JantokColors.muted),
    );
  }
}
