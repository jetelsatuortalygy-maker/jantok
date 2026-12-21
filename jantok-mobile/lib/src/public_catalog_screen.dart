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

/// Two prices: from 18 years and under 18.
class PriceCards extends StatelessWidget {
  const PriceCards({super.key, required this.catalog});
  final Map<String, dynamic> catalog;

  @override
  Widget build(BuildContext context) {
    final prices = catalog['prices'] as Map<String, dynamic>?;
    if (prices == null) return const SizedBox.shrink();
    final days = catalog['serviceDays'] ?? 30;
    return JantokGrid(
      minTileWidth: 260,
      maxColumns: 2,
      spacing: 12,
      children: [
        for (final item in [
          (
            flowText(
              context,
              'Взрослым, 18+',
              'Ересектерге, 18+',
              'Adults, 18+',
            ),
            prices['adultMonthlyKzt'],
            JantokColors.goldLight,
          ),
          (
            flowText(context, 'До 18 лет', '18 жасқа дейін', 'Under 18'),
            prices['teenMonthlyKzt'],
            JantokColors.sky,
          ),
        ])
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: item.$3,
              borderRadius: BorderRadius.circular(JantokRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.$1, style: JantokType.action),
                const SizedBox(height: 4),
                Text(
                  formatKzt(item.$2),
                  style: JantokType.screen.copyWith(
                    fontSize: 28,
                    color: JantokColors.forest,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  flowText(
                    context,
                    '$days дней: завтрак, обед и ужин с доставкой',
                    '$days күн: таңғы, түскі және кешкі ас, жеткізуімен',
                    '$days days: breakfast, lunch and dinner, delivered',
                  ),
                  style: JantokType.caption.copyWith(color: JantokColors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
