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

IconData allergenIcon(String code) => switch (code.toUpperCase()) {
  'MILK' => Icons.local_drink_rounded,
  'EGG' || 'EGGS' => Icons.egg_rounded,
  'OATS' => Icons.rice_bowl_rounded,
  'GLUTEN' || 'WHEAT' || 'CEREALS' => Icons.grass_rounded,
  'FISH' => Icons.set_meal_rounded,
  'CRUSTACEANS' || 'SHELLFISH' || 'MOLLUSCS' => Icons.water_rounded,
  'PEANUT' || 'PEANUTS' || 'NUTS' || 'TREE_NUTS' => Icons.spa_rounded,
  'SOY' || 'SOYA' => Icons.eco_rounded,
  'SESAME' || 'SESAME_SEEDS' => Icons.grain_rounded,
  'CELERY' => Icons.park_rounded,
  'MUSTARD' => Icons.local_florist_rounded,
  'SULPHITES' || 'SULFITES' => Icons.science_rounded,
  'LUPIN' || 'LUPINS' => Icons.local_florist_rounded,
  _ => Icons.restaurant_rounded,
};

class AllergenArtwork extends StatelessWidget {
  const AllergenArtwork(this.code, {super.key, this.size = 48});
  final String code;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _FoodPainter(code.toUpperCase())),
    ),
  );
}

class _FoodPainter extends CustomPainter {
  _FoodPainter(this.code);
  final String code;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    final paint = Paint()..isAntiAlias = true;
    void oval(Rect rect, Color color) {
      paint
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawOval(rect, paint);
    }

    void box(Rect rect, Color color, [double radius = 5]) {
      paint
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        paint,
      );
    }

    void line(Offset a, Offset b, Color color, [double width = 2]) {
      paint
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, paint);
      paint.style = PaintingStyle.fill;
    }

    const green = Color(0xFF477C2B),
        dark = Color(0xFF0F3D2E),
        beige = Color(0xFFD4AB73),
        gold = Color(0xFFB18336),
        blue = Color(0xFFE5EFFB);
    if (code == 'MILK') {
      box(const Rect.fromLTWH(12, 12, 24, 30), const Color(0xFFFFFFFF));
      box(const Rect.fromLTWH(12, 21, 24, 14), blue, 0);
      final path = Path()
        ..moveTo(12, 12)
        ..lineTo(18, 5)
        ..lineTo(31, 5)
        ..lineTo(36, 12)
        ..close();
      paint.color = green;
      canvas.drawPath(path, paint);
      oval(const Rect.fromLTWH(21, 24, 7, 8), dark);
      line(const Offset(31, 15), const Offset(31, 38), const Color(0xFF52645A));
    } else if (code.contains('EGG')) {
      final path = Path()
        ..moveTo(24, 5)
        ..cubicTo(39, 13, 44, 42, 24, 43)
        ..cubicTo(4, 42, 9, 13, 24, 5)
        ..close();
      paint.color = const Color(0xFFF5DDAC);
      canvas.drawPath(path, paint);
      oval(const Rect.fromLTWH(17, 24, 15, 13), gold);
    } else if (code == 'OATS') {
      final bowl = Path()
        ..moveTo(6, 23)
        ..quadraticBezierTo(9, 42, 24, 42)
        ..quadraticBezierTo(39, 42, 42, 23)
        ..close();
      paint.color = blue;
      canvas.drawPath(bowl, paint);
      oval(const Rect.fromLTWH(6, 16, 36, 15), beige);
      for (var i = 0; i < 6; i++) {
        oval(
          Rect.fromLTWH(10 + (i % 3) * 10, 18 + (i ~/ 3) * 5, 8, 4),
          const Color(0xFFFFF0CD),
        );
      }
      line(const Offset(11, 34), const Offset(37, 34), green);
    } else if (code == 'GLUTEN' || code == 'WHEAT' || code == 'CEREALS') {
      line(const Offset(11, 42), const Offset(34, 7), gold, 3);
      for (var i = 0; i < 5; i++) {
        oval(Rect.fromLTWH(13 + i * 4, 29 - i * 5, 10, 6), beige);
        oval(Rect.fromLTWH(23 + i * 3, 30 - i * 5, 10, 6), gold);
      }
    } else if (code == 'FISH') {
      oval(const Rect.fromLTWH(6, 14, 29, 21), blue);
      final p = Path()
        ..moveTo(32, 24)
        ..lineTo(44, 12)
        ..lineTo(44, 36)
        ..close();
      paint.color = green;
      canvas.drawPath(p, paint);
      oval(const Rect.fromLTWH(12, 20, 4, 4), dark);
      line(const Offset(24, 18), const Offset(24, 31), green);
    } else if (code.contains('NUT') || code.contains('PEANUT')) {
      oval(const Rect.fromLTWH(8, 9, 18, 30), beige);
      oval(const Rect.fromLTWH(24, 14, 17, 27), gold);
      line(const Offset(17, 13), const Offset(17, 35), dark);
      line(const Offset(32, 18), const Offset(32, 36), dark);
    } else if (code.contains('SESAME')) {
      for (var i = 0; i < 9; i++) {
        final x = 8 + (i % 3) * 13.0, y = 9 + (i ~/ 3) * 12.0;
        oval(Rect.fromLTWH(x, y, 7, 11), i.isEven ? gold : beige);
      }
    } else if (code == 'SOY' || code == 'SOYA') {
      oval(const Rect.fromLTWH(4, 16, 40, 18), green);
      for (var i = 0; i < 3; i++) {
        oval(Rect.fromLTWH(8 + i * 11, 20, 9, 10), const Color(0xFFE3F1EA));
      }
    } else if (code == 'CELERY' || code.contains('LUPIN')) {
      for (var i = 0; i < 3; i++) {
        line(Offset(19 + i * 5, 41), Offset(10 + i * 13, 14), green, 4);
        oval(Rect.fromLTWH(4 + i * 13, 6, 16, 14), green);
      }
    } else if (code.contains('CRUST') ||
        code.contains('SHELL') ||
        code.contains('MOLLUSC')) {
      paint
        ..color = beige
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8;
      canvas.drawArc(const Rect.fromLTWH(8, 9, 30, 30), -.9, 4.9, false, paint);
      paint.style = PaintingStyle.fill;
      oval(const Rect.fromLTWH(24, 8, 12, 10), gold);
      oval(const Rect.fromLTWH(29, 10, 3, 3), dark);
    } else if (code.contains('SUL')) {
      box(const Rect.fromLTWH(18, 4, 12, 13), green);
      box(const Rect.fromLTWH(12, 15, 24, 29), blue);
      oval(const Rect.fromLTWH(19, 25, 10, 12), dark);
    } else {
      for (var i = 0; i < 6; i++) {
        final positions = [
          const Offset(24, 9),
          const Offset(35, 15),
          const Offset(35, 29),
          const Offset(24, 35),
          const Offset(12, 29),
          const Offset(12, 15),
        ];
        oval(Rect.fromCircle(center: positions[i], radius: 7), gold);
      }
      oval(const Rect.fromLTWH(18, 17, 13, 13), dark);
    }
  }

  @override
  bool shouldRepaint(_FoodPainter oldDelegate) => oldDelegate.code != code;
}
