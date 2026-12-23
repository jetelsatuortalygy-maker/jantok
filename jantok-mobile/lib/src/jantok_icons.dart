import 'package:flutter/material.dart';

// Filled, rounded silhouettes matching the supplied navigation reference.
class JantokIcon extends StatelessWidget {
  const JantokIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final resolved = switch (icon) {
      Icons.home_outlined => Icons.home_rounded,
      Icons.restaurant_menu_outlined ||
      Icons.restaurant_menu => Icons.restaurant_rounded,
      Icons.local_shipping_outlined => Icons.local_shipping_rounded,
      Icons.star_outline_rounded => Icons.star_rounded,
      Icons.person_outline_rounded ||
      Icons.person_outline => Icons.person_rounded,
      Icons.calendar_month_outlined ||
      Icons.calendar_today_outlined => Icons.calendar_month_rounded,
      Icons.notifications_outlined => Icons.notifications_rounded,
      Icons.chat_bubble_outline ||
      Icons.chat_bubble_outline_rounded ||
      Icons.support_agent => Icons.chat_bubble_rounded,
      Icons.favorite_border => Icons.favorite_rounded,
      Icons.location_on_outlined ||
      Icons.location_on => Icons.location_on_rounded,
      Icons.shopping_bag_outlined ||
      Icons.shopping_cart_outlined => Icons.shopping_bag_rounded,
      Icons.access_time || Icons.schedule => Icons.watch_later_rounded,
      Icons.add_circle_outline => Icons.add_circle_rounded,
      Icons.check_circle_outline => Icons.check_circle_rounded,
      Icons.eco_outlined => Icons.eco_rounded,
      _ => icon,
    };
    final theme = IconTheme.of(context);
    return Icon(
      resolved,
      size: size ?? theme.size ?? 24,
      color: color ?? theme.color,
      semanticLabel: semanticLabel,
    );
  }
}

/// Colour picture of a food or an activity from `assets/food`.
class FoodIcon extends StatelessWidget {
  const FoodIcon(this.name, {super.key, this.size = 48});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/food/$name.webp',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Picture for an allergen code from the server catalog.
String allergenFood(String code) => switch (code.toUpperCase()) {
  'MILK' => 'milk',
  'EGG' || 'EGGS' => 'egg',
  'OATS' => 'oats',
  'GLUTEN' || 'WHEAT' || 'CEREALS' => 'bread',
  'FISH' => 'fish',
  'CRUSTACEANS' => 'shrimp',
  'SHELLFISH' => 'crab',
  'MOLLUSCS' => 'oyster',
  'PEANUT' || 'PEANUTS' => 'peanut',
  'WALNUT' || 'NUTS' || 'TREE_NUTS' => 'walnut',
  'SOY' || 'SOYA' => 'soy',
  'SESAME' || 'SESAME_SEEDS' => 'sesame',
  'CELERY' => 'leafy',
  'LUPIN' || 'LUPINS' => 'lupin',
  'SULPHITES' || 'SULFITES' => 'wine',
  _ => 'pot',
};

/// Picture for a diet code from the server catalog.
String dietFood(String code) => switch (code.toUpperCase()) {
  'VEGAN' => 'sprout',
  'VEGETARIAN' => 'salad',
  _ => 'bento',
};
