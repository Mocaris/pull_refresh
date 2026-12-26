// Unmodified geometry from EasyRefresh dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862.
// Only class names/imports adapted. MIT; see ../../THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;
import 'package:flutter/widgets.dart';

const _kBallRadius = 16.0;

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

class ReferenceBallPainter extends CustomPainter {
  final Color color;
  final double ballCenterY;
  final double? reboundOffset;

  ReferenceBallPainter({
    required this.color,
    required this.ballCenterY,
    this.reboundOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final width = size.width;
    final height = size.height;
    final path = Path();
    path.addOval(
      Rect.fromCircle(
        center: Offset(width / 2, ballCenterY),
        radius: _kBallRadius,
      ),
    );
    final bgPath = _getBezierBackgroundPath(size, reboundOffset ?? height);
    canvas.drawPath(Path.combine(PathOperation.intersect, path, bgPath), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReferenceBallPainter &&
          runtimeType == other.runtimeType &&
          color == other.color &&
          ballCenterY == other.ballCenterY &&
          reboundOffset == other.reboundOffset;

  @override
  int get hashCode =>
      color.hashCode ^ ballCenterY.hashCode ^ reboundOffset.hashCode;
}

class ReferenceBallTailPainter extends CustomPainter {
  final Color color;
  final double ballCenterY;
  final double scale;
  final double reboundOffset;

  ReferenceBallTailPainter({
    required this.color,
    required this.ballCenterY,
    required this.scale,
    required this.reboundOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (reboundOffset - ballCenterY < _kBallRadius) {
      return;
    }
    final paint = Paint()..color = color;
    final width = size.width;
    final bottom = reboundOffset;
    final startY = ballCenterY + _kBallRadius * scale / 2;
    final startX =
        width / 2 +
        math.sqrt(_kBallRadius * _kBallRadius * (1 - scale * scale / 4));
    final bezier1x = (width / 2 + (_kBallRadius * 3 / 4) * (1 - scale));
    final bezier2x = bezier1x + _kBallRadius;
    final path = Path();
    path.moveTo(startX, startY);
    path.quadraticBezierTo(bezier1x, bottom, bezier2x, bottom);
    path.lineTo(width - bezier2x, bottom);
    path.quadraticBezierTo(width - bezier1x, bottom, width - startX, startY);
    final bgPath = _getBezierBackgroundPath(size, reboundOffset);
    canvas.drawPath(Path.combine(PathOperation.intersect, path, bgPath), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate != this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReferenceBallTailPainter &&
          runtimeType == other.runtimeType &&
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

class ReferenceBallDropPainter extends CustomPainter {
  final Color color;
  final double ballCenterY;

  ReferenceBallDropPainter({required this.color, required this.ballCenterY});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final height = size.height;
    final width = size.width;
    Path path = Path();
    final rectPath = Path();
    rectPath.addRect(
      Rect.fromPoints(const Offset(0, 0), Offset(width, height)),
    );
    if (ballCenterY > height) {
      final bezierHeight =
          _kBallRadius *
          ((height + 2 * _kBallRadius - ballCenterY) / (3 * _kBallRadius));
      final bezierWidth = _kBallRadius * _kBallRadius * 2 / bezierHeight;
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
    } else if (ballCenterY > height - _kBallRadius * 2) {
      final scale = 1 - ((ballCenterY - _kBallRadius) / height);
      final bottom = height;
      final startY = ballCenterY + _kBallRadius * scale / 2;
      final startX =
          width / 2 +
          math.sqrt(_kBallRadius * _kBallRadius * (1 - scale * scale / 4));
      final bezier1x = (width / 2 + (_kBallRadius * 3 / 4) * (1 - scale));
      final bezier2x = bezier1x + _kBallRadius;
      path.moveTo(startX, startY);
      path.quadraticBezierTo(bezier1x, bottom, bezier2x, bottom);
      path.lineTo(width - bezier2x, bottom);
      path.quadraticBezierTo(width - bezier1x, bottom, width - startX, startY);
      canvas.drawPath(
        Path.combine(PathOperation.intersect, path, rectPath),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate == this;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReferenceBallDropPainter &&
          runtimeType == other.runtimeType &&
          color == other.color &&
          ballCenterY == other.ballCenterY;

  @override
  int get hashCode => color.hashCode ^ ballCenterY.hashCode;
}
