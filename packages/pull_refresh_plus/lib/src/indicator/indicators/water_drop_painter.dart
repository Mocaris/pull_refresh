// Adapted from SmartRefresher QqPainter; see THIRD_PARTY_NOTICES.md.
import 'package:flutter/widgets.dart';
import 'indicator_support.dart';

/// Paints the original SmartRefresher QqPainter droplet geometry.
class WaterDropPainter extends CustomPainter {
  const WaterDropPainter({
    required this.color,
    required this.stretch,
    this.axis = Axis.vertical,
    this.direction = 1,
  }) : assert(stretch >= 0 && stretch <= 50);
  final Color color;
  final double stretch;
  final Axis axis;
  final double direction;

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    final painter = Paint();
    final double originH = 20.0;
    final double middleW = size.width / 2;

    final double circleSize = 12.0;

    final double scaleRatio = 0.1;

    final double offset = stretch;

    painter.color = color;
    canvas.drawCircle(Offset(middleW, originH), circleSize, painter);
    Path path = Path();
    path.moveTo(middleW - circleSize, originH);

    //drawleft
    path.cubicTo(
      middleW - circleSize,
      originH,
      middleW - circleSize + stretch * scaleRatio,
      originH + offset / 5,
      middleW - circleSize + stretch * scaleRatio * 2,
      originH + offset,
    );
    path.lineTo(
      middleW + circleSize - stretch * scaleRatio * 2,
      originH + offset,
    );
    //draw right
    path.cubicTo(
      middleW + circleSize - stretch * scaleRatio * 2,
      originH + offset,
      middleW + circleSize - stretch * scaleRatio,
      originH + offset / 5,
      middleW + circleSize,
      originH,
    );
    //draw upper circle
    path.moveTo(middleW - circleSize, originH);
    path.arcToPoint(
      Offset(middleW + circleSize, originH),
      radius: Radius.circular(circleSize),
    );

    //draw lowwer circle
    path.moveTo(
      middleW + circleSize - stretch * scaleRatio * 2,
      originH + offset,
    );
    path.arcToPoint(
      Offset(middleW - circleSize + stretch * scaleRatio * 2, originH + offset),
      radius: Radius.circular(stretch * scaleRatio),
    );
    path.close();
    canvas.drawPath(path, painter);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterDropPainter oldDelegate) {
    return stretch != oldDelegate.stretch ||
        color != oldDelegate.color ||
        axis != oldDelegate.axis ||
        direction != oldDelegate.direction;
  }
}
