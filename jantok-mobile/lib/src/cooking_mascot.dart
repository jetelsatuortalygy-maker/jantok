import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CookingMascot extends StatefulWidget {
  const CookingMascot({super.key, required this.playing, this.size = 256});
  final bool playing;
  final double size;
  @override
  State<CookingMascot> createState() => _CookingMascotState();
}

class _CookingMascotState extends State<CookingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  ui.Image? atlas;
  @override
  void initState() {
    super.initState();
    loadAtlas();
  }

  Future<void> loadAtlas() async {
    final bytes = await rootBundle.load('assets/mascot/cooking-atlas.png');
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    if (mounted) {
      setState(() => atlas = frame.image);
    } else {
      frame.image.dispose();
    }
  }

  void synchronize() {
    if (widget.playing && !MediaQuery.disableAnimationsOf(context)) {
      if (!motion.isAnimating) motion.repeat();
    } else {
      motion.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    synchronize();
  }

  @override
  void didUpdateWidget(CookingMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    synchronize();
  }

  @override
  void dispose() {
    motion.dispose();
    atlas?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: switch (Localizations.localeOf(context).languageCode) {
      'kk' => 'Аспаз мәзіріңізді дайындап жатыр',
      'en' => 'Chef is preparing your meal plan',
      _ => 'Повар готовит ваш рацион',
    },
    child: SizedBox.square(
      dimension: widget.size,
      child: atlas == null
          ? Image.asset('assets/mascot/chef.png')
          : AnimatedBuilder(
              animation: motion,
              builder: (_, child) => CustomPaint(
                painter: _CookingFrame(
                  atlas!,
                  MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : (motion.value * 16).floor().clamp(0, 15),
                ),
              ),
            ),
    ),
  );
}

class _CookingFrame extends CustomPainter {
  _CookingFrame(this.atlas, this.frame);
  final ui.Image atlas;
  final int frame;
  @override
  void paint(Canvas canvas, Size size) {
    final w = atlas.width / 4, h = atlas.height / 4;
    canvas.drawImageRect(
      atlas,
      Rect.fromLTWH((frame % 4) * w, (frame ~/ 4) * h, w, h),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_CookingFrame oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.atlas != atlas;
}
