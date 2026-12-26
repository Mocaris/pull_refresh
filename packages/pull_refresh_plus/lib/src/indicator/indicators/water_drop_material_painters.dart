// Adapted from SmartRefresher WaterDropMaterial painters; see THIRD_PARTY_NOTICES.md.
import 'package:flutter/widgets.dart';
import 'indicator_support.dart';

/// Paints the curved WaterDropMaterial tether.
class WaterMaterialTetherPainter extends CustomPainter {
  const WaterMaterialTetherPainter({
    required this.color,
    required this.slide,
    required this.ratio,
    this.axis = Axis.vertical,
    this.direction = 1,
  });
  final Color color;
  final double slide;
  final double ratio;
  final Axis axis;
  final double direction;

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    final Paint paint = Paint();
    paint.color = color;
    final Path path = Path();
    path.moveTo(size.width / 2 - 20.0, slide * 100.0 + 20.0);
    path.conicTo(
      size.width / 2,
      slide * 100.0 - 70.0 * (ratio - slide),
      size.width / 2 + 20.0,
      slide * 100.0 + 20.0,
      10.0 * (ratio - slide),
    );
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterMaterialTetherPainter oldDelegate) {
    return slide != oldDelegate.slide ||
        ratio != oldDelegate.ratio ||
        color != oldDelegate.color ||
        axis != oldDelegate.axis ||
        direction != oldDelegate.direction;
  }
}

/// Paints the WaterDropMaterial cubic Bezier path.
class WaterMaterialBezierPainter extends CustomPainter {
  const WaterMaterialBezierPainter({
    required this.value,
    required this.color,
    this.axis = Axis.vertical,
    this.direction = 1,
  });
  final double value;
  final Color color;
  final Axis axis;
  final double direction;

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    final double middleX = size.width / 2;
    final Paint paint = Paint();
    paint.color = color;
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterMaterialBezierPainter oldDelegate) {
    return oldDelegate.value != value ||
        color != oldDelegate.color ||
        axis != oldDelegate.axis ||
        direction != oldDelegate.direction;
  }
}
