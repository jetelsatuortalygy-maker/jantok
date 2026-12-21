import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'design_system.dart' show JantokColors;

/// Window widths at which the app changes its layout.
abstract final class JantokBreakpoint {
  /// From here the navigation moves from the bottom to the left side.
  static const tablet = 720.0;

  /// From here the side navigation has room for text next to the icons.
  static const desktop = 1100.0;

  /// Whether the window shows the side navigation. Pages see a narrower
  /// [MediaQuery], so they ask the window itself.
  static bool hasSideBar(BuildContext context) =>
      MediaQueryData.fromView(View.of(context)).size.width >= tablet;
}

/// Readable widths for page content.
abstract final class JantokWidth {
  static const form = 640.0;
  static const page = 1120.0;
}

/// Padding that keeps page content centred with a limited width.
///
/// The width comes from [MediaQuery]; the main shell narrows it by the size of
/// the side navigation.
EdgeInsets pagePadding(
  BuildContext context, {
  double maxWidth = JantokWidth.page,
  double top = 16,
  double bottom = 32,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final gutter = width < 360 ? 16.0 : (width < 1100 ? 24.0 : 32.0);
  final side = math.max(gutter, (width - maxWidth) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

/// Equal-width cards in rows; every card in a row has the same height.
class JantokGrid extends StatelessWidget {
  const JantokGrid({
    super.key,
    required this.children,
    this.spacing = 16,
    this.runSpacing,
    this.minTileWidth = 230,
    this.minColumns = 1,
    this.maxColumns = 4,
  });
  final List<Widget> children;
  final double spacing, minTileWidth;

  /// Space between rows; the same as [spacing] when null.
  final double? runSpacing;
  final int minColumns, maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = ((box.maxWidth + spacing) / (minTileWidth + spacing))
          .floor()
          .clamp(minColumns, maxColumns);
      return Column(
        children: [
          for (var row = 0; row < children.length; row += columns)
            Padding(
              padding: EdgeInsets.only(
                top: row == 0 ? 0 : runSpacing ?? spacing,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = row; i < row + columns; i++) ...[
                      if (i > row) SizedBox(width: spacing),
                      Expanded(
                        child: i < children.length
                            ? children[i]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Ivory page background with quiet one-colour figures of the Jantok character.
class JantokBackdrop extends StatelessWidget {
  const JantokBackdrop({super.key, required this.child, this.force = false});
  final Widget child;

  /// Paint even when a page background is already there. Page transitions need
  /// it: two pages overlap while one replaces the other.
  final bool force;

  @override
  Widget build(BuildContext context) {
    if (!force &&
        context.getInheritedWidgetOfExactType<_BackdropScope>() != null) {
      return child;
    }
    return _BackdropScope(
      child: ColoredBox(
        color: JantokColors.ivory,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(child: _Figures()),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _BackdropScope extends InheritedWidget {
  const _BackdropScope({required super.child});
  @override
  bool updateShouldNotify(_BackdropScope oldWidget) => false;
}

class _Figures extends StatelessWidget {
  const _Figures();
  static const _color = Color(0xFFF1EFEA);

  // x and y as a share of one pattern tile, height in pixels, image, tilt.
  static const _pattern = [
    (.02, .02, 170.0, 1, -.10),
    (.66, .05, 58.0, 2, .16),
    (.76, .20, 128.0, 3, .08),
    (.40, .30, 46.0, 1, -.18),
    (.04, .42, 64.0, 3, .12),
    (.34, .48, 150.0, 2, .06),
    (.84, .54, 52.0, 1, -.12),
    (.06, .70, 118.0, 2, -.06),
    (.62, .74, 176.0, 1, .10),
    (.44, .90, 50.0, 3, -.14),
  ];
  static const _tile = Size(430, 860);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!box.hasBoundedWidth || !box.hasBoundedHeight) {
        return const SizedBox.shrink();
      }
      return ClipRect(
        child: Stack(
          children: [
            for (var column = 0; column * _tile.width < box.maxWidth; column++)
              for (var row = 0; row * _tile.height < box.maxHeight; row++)
                for (final figure in _pattern)
                  Positioned(
                    left: (column + figure.$1) * _tile.width,
                    // Neighbouring columns are shifted so rows do not line up.
                    top:
                        (row + figure.$2) * _tile.height -
                        (column.isOdd ? _tile.height * .23 : 0),
                    height: figure.$3,
                    child: Transform.rotate(
                      angle: figure.$5,
                      child: Image.asset(
                        'assets/mascot/figure-${figure.$4}.png',
                        height: figure.$3,
                        color: _color,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
          ],
        ),
      );
    },
  );
}

/// Cross-fades pages; each page brings its own [JantokBackdrop].
class JantokPageTransitionsBuilder extends PageTransitionsBuilder {
  const JantokPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final page = JantokBackdrop(force: true, child: child);
    // Keep the swipe-back gesture where people expect it.
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return const CupertinoPageTransitionsBuilder().buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        page,
      );
    }
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: page,
    );
  }
}
