import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'texts.dart';

class JantokMascot extends StatefulWidget {
  const JantokMascot({
    super.key,
    this.height = 205,
    this.scene = 'welcome',
    this.celebrate = false,
  });
  final double height;
  final String scene;
  final bool celebrate;
  @override
  State<JantokMascot> createState() => _JantokMascotState();
}

class _JantokMascotState extends State<JantokMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: flowText(
        context,
        'Помощник Jantok',
        'Jantok көмекшісі',
        'Jantok companion',
      ),
      image: true,
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: motion,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0,
              reduced ? 0 : math.sin(motion.value * math.pi) * -5,
            ),
            child: Transform.rotate(
              angle: reduced ? 0 : (motion.value - .5) * .025,
              child: child,
            ),
          ),
          child: Image.asset(
            'assets/mascot/${widget.scene}.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, e, s) =>
                Image.asset('assets/mascot/welcome.png', fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}
