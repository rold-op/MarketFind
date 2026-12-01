import 'package:material_ui/material_ui.dart';

/// State-preserving animated stack for switching between app sections/tabs.
///
/// Preserves scroll positions, form controllers, and loaded state across all
/// children (like [IndexedStack]) while playing a smooth directional crossfade
/// and subtle horizontal glide on every section switch.
class AnimatedSectionStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;
  final Curve curve;
  final double slideOffset;

  const AnimatedSectionStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 260),
    this.curve = Curves.easeOutCubic,
    this.slideOffset = 0.045,
  });

  @override
  State<AnimatedSectionStack> createState() => _AnimatedSectionStackState();
}

class _AnimatedSectionStackState extends State<AnimatedSectionStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _previousIndex;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _previousIndex = widget.index;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    )..addStatusListener(_handleStatusChanged);
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        mounted &&
        _previousIndex != widget.index) {
      setState(() => _previousIndex = widget.index);
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedSectionStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (widget.index != oldWidget.index) {
      _previousIndex = oldWidget.index;
      _direction = widget.index > oldWidget.index ? 1 : -1;

      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion) {
        _previousIndex = widget.index;
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final isAnimating = _controller.isAnimating;
        final t = widget.curve.transform(_controller.value.clamp(0.0, 1.0));

        return Stack(
          fit: StackFit.expand,
          children: List<Widget>.generate(widget.children.length, (i) {
            final isCurrent = i == widget.index;
            final isOutgoing =
                isAnimating && i == _previousIndex && i != widget.index;
            final isVisible = isCurrent || isOutgoing;

            Widget slot = RepaintBoundary(child: widget.children[i]);

            if (isAnimating && isVisible) {
              final opacity = isCurrent ? t : (1.0 - t).clamp(0.0, 1.0);
              final dx = isCurrent
                  ? (1.0 - t) * widget.slideOffset * _direction
                  : -t * (widget.slideOffset * 0.65) * _direction;

              slot = FractionalTranslation(
                translation: Offset(dx, 0),
                child: Opacity(
                  opacity: opacity,
                  child: slot,
                ),
              );
            }

            return Offstage(
              offstage: !isVisible,
              child: TickerMode(
                enabled: isVisible,
                child: IgnorePointer(
                  ignoring: !isCurrent,
                  child: slot,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
