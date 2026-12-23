import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design_system.dart';
import 'texts.dart';

/// The character stands still, a ring around it fills up and food circles it.
class OrbitLoader extends StatefulWidget {
  const OrbitLoader({super.key, this.size = 300});
  final double size;

  static const foods = [
    'carrot',
    'fish',
    'broccoli',
    'egg',
    'tomato',
    'avocado',
    'bread',
    'apple',
  ];

  @override
  State<OrbitLoader> createState() => _OrbitLoaderState();
}

class _OrbitLoaderState extends State<OrbitLoader>
    with TickerProviderStateMixin {
  late final orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  // The server does not report progress, so the ring approaches the end and
  // waits there: it is full only when the result replaces this screen.
  late final progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      orbit.stop();
      progress.value = .5;
    } else {
      if (!orbit.isAnimating) orbit.repeat();
      if (!progress.isAnimating && progress.value == 0) progress.forward();
    }
  }

  @override
  void dispose() {
    orbit.dispose();
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final food = size * .145;
    final radius = (size - food) / 2;
    return Semantics(
      label: flowText(
        context,
        'Собираем ваш рацион',
        'Рационыңызды құрастырып жатырмыз',
        'Putting your plan together',
      ),
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size * .62,
              height: size * .62,
              decoration: const BoxDecoration(
                color: JantokColors.sageLight,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox.square(
              dimension: size * .66,
              child: AnimatedBuilder(
                animation: progress,
                builder: (_, _) => CircularProgressIndicator(
                  value: Curves.easeOutCubic.transform(progress.value) * .94,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  backgroundColor: JantokColors.cream,
                  color: JantokColors.progressGreen,
                ),
              ),
            ),
            Image.asset(
              'assets/mascot/food.png',
              height: size * .5,
              filterQuality: FilterQuality.high,
            ),
            AnimatedBuilder(
              animation: orbit,
              builder: (_, _) => Stack(
                alignment: Alignment.center,
                children: [
                  for (var i = 0; i < OrbitLoader.foods.length; i++)
                    Transform.translate(
                      offset: Offset.fromDirection(
                        2 *
                            math.pi *
                            (orbit.value + i / OrbitLoader.foods.length),
                        radius,
                      ),
                      child: FoodIcon(OrbitLoader.foods[i], size: food),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
