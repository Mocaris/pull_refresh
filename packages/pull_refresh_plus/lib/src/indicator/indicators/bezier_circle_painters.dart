// Adapted from EasyRefresh BezierCircle painters; see THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'indicator_support.dart';

const _ballRadius = 16.0;

Path _getBezierBackgroundPath(Size size, double reboundOffset) {
  final width = size.width;
  final height = size.height;
  final path = Path();
  path.moveTo(width, height);
  path.lineTo(width, 0);
  path.lineTo(0, 0);
  path.lineTo(0, height);
  path.quadraticBezierTo(
    width / 2,
    (reboundOffset - height) * 2 + height,
    width,
    height,
  );
  return path;
}

/// Paints one BezierCircle merging ball.
class BezierBallPainter extends CustomPainter {
  final Axis axis;
  final double direction;
  final Color color;
  final double ballCenterY;
  final double? reboundOffset;

  BezierBallPainter({
    required this.color,
    this.axis = Axis.vertical,
    this.direction = 1,
    required this.ballCenterY,
    this.reboundOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    final paint = Paint()..color = color;
    final width = size.width;
    final height = size.height;
    final path = Path();
    path.addOval(
      Rect.fromCircle(
        center: Offset(width / 2, ballCenterY),
        radius: _ballRadius,
      ),
    );
    final bgPath = _getBezierBackgroundPath(size, reboundOffset ?? height);
    canvas.drawPath(Path.combine(PathOperation.intersect, path, bgPath), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BezierBallPainter &&
          runtimeType == other.runtimeType &&
          axis == other.axis &&
          direction == other.direction &&
          color == other.color &&
          ballCenterY == other.ballCenterY &&
          reboundOffset == other.reboundOffset;

  @override
  int get hashCode =>
      color.hashCode ^ ballCenterY.hashCode ^ reboundOffset.hashCode;
}

/// Paints the tail of a BezierCircle ball.
class BezierBallTailPainter extends CustomPainter {
  final Axis axis;
  final double direction;
  final Color color;
  final double ballCenterY;
  final double scale;
  final double reboundOffset;

  BezierBallTailPainter({
    required this.color,
    this.axis = Axis.vertical,
    this.direction = 1,
    required this.ballCenterY,
    required this.scale,
    required this.reboundOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    if (reboundOffset - ballCenterY < _ballRadius) {
      canvas.restore();
      return;
    }
    final paint = Paint()..color = color;
    final width = size.width;
    final bottom = reboundOffset;
    final startY = ballCenterY + _ballRadius * scale / 2;
    final startX =
        width / 2 +
        math.sqrt(
          math.max(0.0, _ballRadius * _ballRadius * (1 - scale * scale / 4)),
        );
    final bezier1x = (width / 2 + (_ballRadius * 3 / 4) * (1 - scale));
    final bezier2x = bezier1x + _ballRadius;
    final path = Path();
    path.moveTo(startX, startY);
    path.quadraticBezierTo(bezier1x, bottom, bezier2x, bottom);
    path.lineTo(width - bezier2x, bottom);
    path.quadraticBezierTo(width - bezier1x, bottom, width - startX, startY);
    final bgPath = _getBezierBackgroundPath(size, reboundOffset);
    canvas.drawPath(Path.combine(PathOperation.intersect, path, bgPath), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BezierBallTailPainter &&
          runtimeType == other.runtimeType &&
          axis == other.axis &&
          direction == other.direction &&
          color == other.color &&
          ballCenterY == other.ballCenterY &&
          scale == other.scale &&
          reboundOffset == other.reboundOffset;

  @override
  int get hashCode =>
      color.hashCode ^
      ballCenterY.hashCode ^
      scale.hashCode ^
      reboundOffset.hashCode;
}

/// Paints the BezierCircle completion drop.
class BezierBallDropPainter extends CustomPainter {
  final Axis axis;
  final double direction;
  final Color color;
  final double ballCenterY;

  BezierBallDropPainter({
    required this.color,
    this.axis = Axis.vertical,
    this.direction = 1,
    required this.ballCenterY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    size = orientIndicatorCanvas(canvas, size, axis, direction);
    final paint = Paint()..color = color;
    final height = size.height;
    final width = size.width;
    Path path = Path();
    final rectPath = Path();
    rectPath.addRect(
      Rect.fromPoints(const Offset(0, 0), Offset(width, height)),
    );
    if (height <= 0 || ballCenterY >= height + 2 * _ballRadius) {
      canvas.restore();
      return;
    }
    if (ballCenterY > height && ballCenterY < height + 2 * _ballRadius) {
      final bezierHeight =
          _ballRadius *
          ((height + 2 * _ballRadius - ballCenterY) / (3 * _ballRadius));
      final bezierWidth = _ballRadius * _ballRadius * 2 / bezierHeight;
      path.moveTo((width - bezierWidth) / 2, height);
      path.quadraticBezierTo(
        width / 2,
        height - bezierHeight * 2,
        (width + bezierWidth) / 2,
        height,
      );
      path.close();
      canvas.drawPath(
        Path.combine(PathOperation.intersect, path, rectPath),
        paint,
      );
    } else if (ballCenterY > height - _ballRadius * 2) {
      final scale = 1 - ((ballCenterY - _ballRadius) / height);
      final bottom = height;
      final startY = ballCenterY + _ballRadius * scale / 2;
      final startX =
          width / 2 +
          math.sqrt(
            math.max(0.0, _ballRadius * _ballRadius * (1 - scale * scale / 4)),
          );
      final bezier1x = (width / 2 + (_ballRadius * 3 / 4) * (1 - scale));
      final bezier2x = bezier1x + _ballRadius;
      path.moveTo(startX, startY);
      path.quadraticBezierTo(bezier1x, bottom, bezier2x, bottom);
      path.lineTo(width - bezier2x, bottom);
      path.quadraticBezierTo(width - bezier1x, bottom, width - startX, startY);
      canvas.drawPath(
        Path.combine(PathOperation.intersect, path, rectPath),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BezierBallDropPainter &&
          runtimeType == other.runtimeType &&
          axis == other.axis &&
          direction == other.direction &&
          color == other.color &&
          ballCenterY == other.ballCenterY;

  @override
  int get hashCode => color.hashCode ^ ballCenterY.hashCode;
}
