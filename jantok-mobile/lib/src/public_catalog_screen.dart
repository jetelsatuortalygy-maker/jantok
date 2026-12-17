import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart' as legacy;
import 'design_system.dart';
import 'onboarding_flow.dart' show flowText;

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
    );

String formatKzt(num value) {
  final digits = value.round().abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '\u00a0',
  );
  return '${value < 0 ? '-' : ''}$grouped\u00a0₸';
}

class PublicCatalogScreen extends ConsumerWidget {
  const PublicCatalogScreen({super.key, this.onStart});
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = Localizations.localeOf(context).languageCode;
    final catalog = ref.watch(publicCatalogProvider(locale));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          flowText(context, 'Меню и цены', 'Мәзір мен баға', 'Menu & prices'),
        ),
      ),
      body: catalog.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  flowText(
                    context,
                    'Не удалось загрузить меню. Проверьте интернет.',
                    'Мәзір жүктелмеді. Интернетті тексеріңіз.',
                    'Could not load the menu. Check your connection.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(publicCatalogProvider(locale)),
                  child: Text(
                    flowText(context, 'Повторить', 'Қайталау', 'Retry'),
                  ),
                ),
              ],
            ),
          ),
        ),
        data: (data) => _CatalogBody(data: data, onStart: onStart),
      ),
    );
  }
}

class _CatalogBody extends StatelessWidget {
  const _CatalogBody({required this.data, this.onStart});
  final Map<String, dynamic> data;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final prices = data['prices'] as Map<String, dynamic>?;
    final programs = (data['programs'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final meals = (data['meals'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final days = data['serviceDays'];
    final theme = Theme.of(context);
    String mealTitle(String type) => switch (type) {
      'BREAKFAST' => flowText(context, 'Завтраки', 'Таңғы ас', 'Breakfasts'),
      'LUNCH' => flowText(context, 'Обеды', 'Түскі ас', 'Lunches'),
      _ => flowText(context, 'Ужины', 'Кешкі ас', 'Dinners'),
    };
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final meal in meals) {
      grouped.putIfAbsent('${meal['mealType']}', () => []).add(meal);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(
          flowText(
            context,
            'Завтрак, обед и ужин на следующий день привозим вечером. Меню можно менять до 12:00 накануне.',
            'Келесі күнгі таңғы, түскі және кешкі асты кешке жеткіземіз. Мәзірді алдыңғы күні 12:00-ге дейін өзгертуге болады.',
            'Breakfast, lunch and dinner for the next day arrive in the evening. Change the menu until 12:00 the day before.',
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: JantokColors.muted,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          flowText(
            context,
            'Варианты питания',
            'Тамақтану түрлері',
            'Programs',
          ),
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final program in programs)
          Card(
            child: ListTile(
              title: Text('${program['title']}'),
              subtitle: Text('${program['description']}'),
            ),
          ),
        if (prices != null) ...[
          const SizedBox(height: 20),
          Text(
            days is int
                ? flowText(
                    context,
                    'Цена за $days дней',
                    '$days күннің бағасы',
                    'Price for $days days',
                  )
                : flowText(context, 'Цены', 'Баға', 'Prices'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  _PriceRow(
                    flowText(
                      context,
                      'Взрослый (18+)',
                      'Ересек (18+)',
                      'Adult (18+)',
                    ),
                    prices['adultMonthlyKzt'],
                  ),
                  _PriceRow(
                    flowText(
                      context,
                      'Подросток 13–17',
                      'Жасөспірім 13–17',
                      'Teen 13–17',
                    ),
                    prices['teenMonthlyKzt'],
                  ),
                  _PriceRow(
                    flowText(
                      context,
                      'Ребёнок 6–12',
                      'Бала 6–12',
                      'Child 6–12',
                    ),
                    prices['childMonthlyKzt'],
                  ),
                  _PriceRow(
                    flowText(context, 'Малыш до 6', '6 жасқа дейін', 'Under 6'),
                    prices['infantMonthlyKzt'],
                  ),
                  if ((prices['secondMemberDiscountBps'] ?? 0) is int &&
                      (prices['secondMemberDiscountBps'] ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        flowText(
                          context,
                          'Скидка на второго члена семьи ${(prices['secondMemberDiscountBps'] as int) / 100}%, на третьего и далее ${((prices['thirdPlusDiscountBps'] ?? 0) as int) / 100}%.',
                          'Екінші мүшеге ${(prices['secondMemberDiscountBps'] as int) / 100}%, үшіншіден бастап ${((prices['thirdPlusDiscountBps'] ?? 0) as int) / 100}% жеңілдік.',
                          '${(prices['secondMemberDiscountBps'] as int) / 100}% off the second member, ${((prices['thirdPlusDiscountBps'] ?? 0) as int) / 100}% off the third and more.',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        for (final entry in grouped.entries) ...[
          const SizedBox(height: 20),
          Text(mealTitle(entry.key), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final meal in entry.value) _MealTile(meal: meal),
        ],
        if (onStart != null) ...[
          const SizedBox(height: 24),
          FilledButton(
            onPressed: onStart,
            child: Text(
              flowText(
                context,
                'Подобрать меню для семьи',
                'Отбасыма мәзір таңдау',
                'Plan meals for my family',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow(this.label, this.value);
  final String label;
  final Object? value;
  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    title: Text(label),
    trailing: Text(
      value is num ? formatKzt(value as num) : '—',
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
  );
}

class _MealTile extends StatelessWidget {
  const _MealTile({required this.meal});
  final Map<String, dynamic> meal;
  @override
  Widget build(BuildContext context) {
    final photo = '${meal['photoUrl'] ?? ''}';
    return Card(
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 56,
            height: 56,
            child: photo.startsWith('http')
                ? Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _MealPlaceholder(),
                  )
                : const _MealPlaceholder(),
          ),
        ),
        title: Text('${meal['name']}'),
        subtitle: Text(
          [
            if (meal['description'] != null) '${meal['description']}',
            '${meal['caloriesKcal']} ${flowText(context, 'ккал', 'ккал', 'kcal')}',
          ].join('\n'),
        ),
        isThreeLine: meal['description'] != null,
      ),
    );
  }
}

class _MealPlaceholder extends StatelessWidget {
  const _MealPlaceholder();
  @override
  Widget build(BuildContext context) => Container(
    color: JantokColors.goldLight,
    alignment: Alignment.center,
    child: const JantokIcon(Icons.restaurant_rounded, color: JantokColors.gold),
  );
}
