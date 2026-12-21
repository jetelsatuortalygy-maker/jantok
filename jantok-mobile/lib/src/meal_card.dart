import 'package:flutter/material.dart';

import 'design_system.dart';
import 'texts.dart';

/// One dish as a person sees it, whichever endpoint it came from.
class MealView {
  MealView._({
    required this.name,
    required this.description,
    required this.photoUrl,
    required this.mealType,
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.weight,
    required this.ingredients,
    required this.allergens,
  });

  factory MealView.of(BuildContext context, Map<String, dynamic> meal) {
    final locale = Localizations.localeOf(context).languageCode;
    final texts = (meal['translations'] as List? ?? const [])
        .whereType<Map<dynamic, dynamic>>();
    final text =
        texts.where((t) => t['locale'] == locale).firstOrNull ??
        texts.where((t) => t['locale'] == 'ru').firstOrNull;
    final nutrition = meal['nutrition'] is Map
        ? meal['nutrition'] as Map
        : meal;
    String entry(Object? value) => value is Map
        ? catalogText(
            context,
            Map<String, dynamic>.from(
              value['ingredient'] is Map ? value['ingredient'] as Map : value,
            ),
          )
        : '$value';
    return MealView._(
      name: '${text?['name'] ?? catalogText(context, meal)}',
      description: '${text?['description'] ?? meal['description'] ?? ''}',
      photoUrl: '${meal['photoUrl'] ?? ''}',
      mealType: '${meal['mealType'] ?? ''}',
      calories: nutrition['caloriesKcal'] ?? meal['caloriesKcal'],
      protein: nutrition['proteinGrams'],
      fat: nutrition['fatGrams'],
      carbs: nutrition['carbGrams'],
      weight: nutrition['weightGrams'] ?? meal['servingWeightGrams'],
      ingredients: [
        for (final item in meal['ingredients'] as List? ?? const [])
          entry(item),
      ],
      allergens: [
        for (final item in meal['allergens'] as List? ?? const [])
          if (item is Map) (code: '${item['code']}', name: entry(item)),
      ],
    );
  }

  final String name, description, photoUrl, mealType;
  final Object? calories, protein, fat, carbs, weight;
  final List<String> ingredients;
  final List<({String code, String name})> allergens;
}

String mealSlot(BuildContext context, String type) => switch (type) {
  'BREAKFAST' => flowText(context, 'Завтрак', 'Таңғы ас', 'Breakfast'),
  'LUNCH' => flowText(context, 'Обед', 'Түскі ас', 'Lunch'),
  _ => flowText(context, 'Ужин', 'Кешкі ас', 'Dinner'),
};

String kcal(BuildContext context, Object? value) =>
    '${wholeNumber(value)} ${flowText(context, 'ккал', 'ккал', 'kcal')}';

String wholeNumber(Object? value) {
  final number = num.tryParse('$value');
  return number == null ? '—' : '${number.round()}';
}

/// Dish photo that fills its box, with a calm placeholder while it is missing.
class MealPhoto extends StatelessWidget {
  const MealPhoto({super.key, required this.url, this.radius = 0});
  final String url;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: url.startsWith('http')
        ? Image.network(
            url,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : const _PhotoPlaceholder(),
          )
        : const _PhotoPlaceholder(),
  );
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: JantokColors.sageLight,
    child: Center(
      child: FractionallySizedBox(
        widthFactor: .4,
        heightFactor: .5,
        child: FittedBox(child: FoodIcon('bento')),
      ),
    ),
  );
}

/// Dish in a grid: photo on top, name and energy below.
class MealCard extends StatelessWidget {
  const MealCard({
    super.key,
    required this.meal,
    this.onTap,
    this.showSlot = false,
    this.note,
    this.footer,
  });
  final MealView meal;
  final VoidCallback? onTap;
  final bool showSlot;
  final String? note;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Material(
    color: JantokColors.cream,
    borderRadius: BorderRadius.circular(JantokRadius.card),
    clipBehavior: Clip.antiAlias,
    child: JantokTapTarget(
      onTap: onTap,
      borderRadius: BorderRadius.circular(JantokRadius.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: MealPhoto(url: meal.photoUrl),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showSlot) ...[
                  Text(
                    mealSlot(context, meal.mealType),
                    style: JantokType.caption.copyWith(
                      color: JantokColors.gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  meal.name,
                  style: JantokType.action.copyWith(color: JantokColors.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  '${kcal(context, meal.calories)} · ${wholeNumber(meal.weight)} ${flowText(context, 'г', 'г', 'g')}',
                  style: JantokType.caption.copyWith(color: JantokColors.muted),
                ),
                if (note != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    note!,
                    style: JantokType.caption.copyWith(
                      color: JantokColors.danger,
                    ),
                  ),
                ],
                ?footer,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Composition, allergens and nutrition of a dish.
class MealInfoScreen extends StatelessWidget {
  const MealInfoScreen({super.key, required this.meal});
  final Map<String, dynamic> meal;

  @override
  Widget build(BuildContext context) {
    final view = MealView.of(context, meal);
    final wide = MediaQuery.sizeOf(context).width >= JantokBreakpoint.tablet;
    final photo = AspectRatio(
      aspectRatio: 4 / 3,
      child: MealPhoto(url: view.photoUrl, radius: JantokRadius.card),
    );
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(view.name, style: Theme.of(context).textTheme.headlineSmall),
        if (view.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            view.description,
            style: JantokType.body.copyWith(color: JantokColors.muted),
          ),
        ],
        const SizedBox(height: 16),
        NutritionFacts(meal: view),
        const SizedBox(height: 24),
        Text(
          flowText(context, 'Состав', 'Құрамы', 'Ingredients'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(view.ingredients.isEmpty ? '—' : view.ingredients.join(', ')),
        if (view.allergens.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            flowText(context, 'Аллергены', 'Аллергендер', 'Allergens'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final allergen in view.allergens)
                Chip(
                  avatar: FoodIcon(allergenFood(allergen.code), size: 24),
                  label: Text(allergen.name),
                ),
            ],
          ),
        ],
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(mealSlot(context, view.mealType))),
      body: ListView(
        padding: pagePadding(context, maxWidth: wide ? 960 : 640, top: 8),
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: photo),
                const SizedBox(width: 32),
                Expanded(child: facts),
              ],
            )
          else ...[
            photo,
            const SizedBox(height: 20),
            facts,
          ],
        ],
      ),
    );
  }
}

class NutritionFacts extends StatelessWidget {
  const NutritionFacts({super.key, required this.meal});
  final MealView meal;

  @override
  Widget build(BuildContext context) {
    String grams(Object? value) =>
        '${wholeNumber(value)} ${flowText(context, 'г', 'г', 'g')}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: JantokColors.sageLight,
        borderRadius: BorderRadius.circular(JantokRadius.field),
      ),
      child: Row(
        children: [
          for (final item in [
            (
              wholeNumber(meal.calories),
              flowText(context, 'ккал', 'ккал', 'kcal'),
            ),
            (
              grams(meal.protein),
              flowText(context, 'белки', 'ақуыз', 'protein'),
            ),
            (grams(meal.fat), flowText(context, 'жиры', 'май', 'fat')),
            (
              grams(meal.carbs),
              flowText(context, 'углеводы', 'көмірсу', 'carbs'),
            ),
          ])
            Expanded(
              child: Column(
                children: [
                  FittedBox(
                    child: Text(
                      item.$1,
                      style: JantokType.action.copyWith(
                        color: JantokColors.forest,
                      ),
                    ),
                  ),
                  FittedBox(
                    child: Text(
                      item.$2,
                      style: JantokType.caption.copyWith(
                        color: JantokColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
