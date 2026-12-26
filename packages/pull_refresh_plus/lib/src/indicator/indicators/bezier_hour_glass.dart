// Adapted from EasyRefresh / flutter_spinkit (MIT); see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// Code from [https://github.com/jogboms/flutter_spinkit].
/// flutter_spinkit LICENSE [https://github.com/jogboms/flutter_spinkit/blob/master/LICENSE].
class BezierHourGlass extends StatefulWidget {
  const BezierHourGlass({
    // ignore: unused_element_parameter
    super.key,
    required this.color,
    this.size = 32.0,
    this.disableAnimations = false,
  });

  final Color color;
  final double size;
  final bool disableAnimations;

  @override
  BezierHourGlassState createState() => BezierHourGlassState();
}

/// Drives the rotating Bezier hourglass animation.
class BezierHourGlassState extends State<BezierHourGlass>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..addListener(() => setState(() {}));
    _animation = Tween(begin: 0.0, end: 8.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeOut),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BezierHourGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.disableAnimations ||
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Transform(
        transform: Matrix4.identity()..rotateZ((_animation.value) * math.pi),
        alignment: FractionalOffset.center,
        child: CustomPaint(
          painter: HourGlassPainter(weight: 90, color: widget.color),
          child: SizedBox.fromSize(size: Size.square(widget.size)),
        ),
      ),
    );
  }
}

/// Paints the rotating Bezier hourglass.
class HourGlassPainter extends CustomPainter {
  HourGlassPainter({required this.weight, required Color color})
    : _paint = Paint()
        ..color = color
        ..strokeWidth = 1.0;

  final Paint _paint;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromPoints(Offset.zero, Offset(size.width, size.height));
    canvas.drawArc(rect, 0.0, getRadian(weight), true, _paint);
    canvas.drawArc(rect, getRadian(180.0), getRadian(weight), true, _paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;

  double getRadian(double angle) => math.pi / 180 * angle;
}
