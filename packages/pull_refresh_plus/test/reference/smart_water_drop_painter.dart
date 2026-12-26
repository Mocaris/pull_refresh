// Unmodified geometry from SmartRefresher 0be096c1a822fb03b38115cd76d1bee7e5afdaa2.
// Only class names/imports adapted. MIT; see ../../THIRD_PARTY_NOTICES.md.
import 'package:flutter/widgets.dart';

class ReferenceQqPainter extends CustomPainter {
  final Color? color;
  final Animation<double>? listener;

  double get value => listener!.value;
  final Paint painter = Paint();

  ReferenceQqPainter({this.color, this.listener}) : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final double originH = 20.0;
    final double middleW = size.width / 2;

    final double circleSize = 12.0;

    final double scaleRatio = 0.1;

    final double offset = value;

    painter.color = color!;
    canvas.drawCircle(Offset(middleW, originH), circleSize, painter);
    Path path = Path();
    path.moveTo(middleW - circleSize, originH);

    //drawleft
    path.cubicTo(
      middleW - circleSize,
      originH,
      middleW - circleSize + value * scaleRatio,
      originH + offset / 5,
      middleW - circleSize + value * scaleRatio * 2,
      originH + offset,
    );
    path.lineTo(
      middleW + circleSize - value * scaleRatio * 2,
      originH + offset,
    );
    //draw right
    path.cubicTo(
      middleW + circleSize - value * scaleRatio * 2,
      originH + offset,
      middleW + circleSize - value * scaleRatio,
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
      middleW + circleSize - value * scaleRatio * 2,
      originH + offset,
    );
    path.arcToPoint(
      Offset(middleW - circleSize + value * scaleRatio * 2, originH + offset),
      radius: Radius.circular(value * scaleRatio),
    );
    path.close();
    canvas.drawPath(path, painter);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) {
    // TODO: implement shouldRepaint
    return oldDelegate != this;
  }
}
