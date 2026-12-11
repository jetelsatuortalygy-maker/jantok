import 'package:flutter/material.dart';

/// Paint feedback above opaque images/cards without changing their geometry.
class JantokTapTarget extends StatefulWidget {
  const JantokTapTarget({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.hoverDuration = const Duration(milliseconds: 180),
  });
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final Duration hoverDuration;
  @override
  State<JantokTapTarget> createState() => _JantokTapTargetState();
}

class _JantokTapTargetState extends State<JantokTapTarget> {
  bool hovered = false, focused = false, pressed = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final radius = widget.borderRadius ?? BorderRadius.circular(16);
    final primary = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: widget.onTap,
      borderRadius: radius,
      hoverDuration: widget.hoverDuration,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onHover: (value) => setState(() => hovered = value),
      onFocusChange: (value) => setState(() => focused = value),
      onHighlightChanged: (value) => setState(() => pressed = value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: widget.hoverDuration,
                  curve: Curves.ease,
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: enabled
                        ? primary.withValues(
                            alpha: pressed
                                ? 0.14
                                : hovered
                                ? 0.06
                                : focused
                                ? 0.10
                                : 0,
                          )
                        : Colors.transparent,
                    border: Border.all(
                      color: enabled && focused ? primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
