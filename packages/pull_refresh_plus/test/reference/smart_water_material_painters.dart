// Unmodified geometry from SmartRefresher 0be096c1a822fb03b38115cd76d1bee7e5afdaa2.
// Only class names/imports adapted. MIT; see ../../THIRD_PARTY_NOTICES.md.
import 'package:flutter/widgets.dart';

class ReferenceWaterPainter extends CustomPainter {
  final Color? color;
  final Animation<Offset>? listener;

  Offset get offset => listener!.value;
  final double? ratio;

  ReferenceWaterPainter({this.color, this.listener, this.ratio})
    : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint();
    paint.color = color!;
    final Path path = Path();
    path.moveTo(size.width / 2 - 20.0, offset.dy * 100.0 + 20.0);
    path.conicTo(
      size.width / 2,
      offset.dy * 100.0 - 70.0 * (ratio! - offset.dy),
      size.width / 2 + 20.0,
      offset.dy * 100.0 + 20.0,
      10.0 * (ratio! - offset.dy),
    );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(ReferenceWaterPainter oldDelegate) {
    return this != oldDelegate || offset != oldDelegate.offset;
  }
}

class ReferenceWaterBezierPainter extends CustomPainter {
  final AnimationController? listener;
  final Color? color;

  double get value => listener!.value;

  ReferenceWaterBezierPainter({this.listener, this.color})
    : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final double middleX = size.width / 2;
    final Paint paint = Paint();
    paint.color = color!;
    if (value < 0.5) {
      final Path path = Path();
      path.moveTo(0.0, 0.0);
      path.quadraticBezierTo(middleX, 70.0 * value, size.width, 0.0);
      canvas.drawPath(path, paint);
    } else if (value <= 1.0) {
      final Path path = Path();
      final double offsetY = 60.0 * (value - 0.5) + 20.0;
      path.moveTo(0.0, 0.0);
      path.quadraticBezierTo(
        middleX + 40.0 * (value - 0.5),
        40.0 - 40.0 * value,
        middleX - 10.0,
        offsetY,
      );
      path.lineTo(middleX + 10.0, offsetY);
      path.quadraticBezierTo(
        middleX - 40.0 * (value - 0.5),
        40.0 - 40.0 * value,
        size.width,
        0.0,
      );
      path.moveTo(size.width, 0.0);
      path.lineTo(0.0, 0.0);
      canvas.drawPath(path, paint);
    } else {
      final Path path = Path();
      path.moveTo(0.0, 0.0);
      path.conicTo(middleX, 60.0 * (1.5 - value), size.width, 0.0, 5.0);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(ReferenceWaterBezierPainter oldDelegate) {
    return this != oldDelegate || oldDelegate.value != value;
  }
}
