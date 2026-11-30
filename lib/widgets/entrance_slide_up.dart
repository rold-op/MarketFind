import 'package:material_ui/material_ui.dart';

class EntranceSlideUp extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double beginOffsetY;
  final Curve curve;

  const EntranceSlideUp({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 520),
    this.beginOffsetY = 0.14,
    this.curve = Curves.easeOutCubic,
  });

  @override
  State<EntranceSlideUp> createState() => _EntranceSlideUpState();
}

class _EntranceSlideUpState extends State<EntranceSlideUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _rebuildAnimations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void didUpdateWidget(covariant EntranceSlideUp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.beginOffsetY != widget.beginOffsetY ||
        oldWidget.curve != widget.curve) {
      _rebuildAnimations();
      if (_controller.isCompleted) {
        _controller.value = 1.0;
      }
    }
  }

  void _rebuildAnimations() {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.beginOffsetY),
      end: Offset.zero,
    ).animate(curved);

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(curved);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: widget.child,
      ),
    );
  }
}
