import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'indicator.dart';
import 'styles/indicator_style_layout.dart';
import 'styles/indicator_viewport.dart';

/// Resolved indicator, state, layout and geometry for one frame.
typedef IndicatorPresentation = ({
  PullRefreshIndicator indicator,
  PullRefreshIndicatorState state,
  IndicatorStyleLayout layout,
  IndicatorGeometry geometry,
  bool behindContent,
  bool visible,
});

/// Stacks indicators and translates the child content for pull motion.
class PullRefreshLayout extends StatelessWidget {
  const PullRefreshLayout({
    super.key,
    required this.child,
    required this.header,
    required this.footer,
    required this.pullDown,
    required this.contentOffset,
    required this.nativeOverscroll,
    this.axisDirection = AxisDirection.down,
    this.leadingOverlap = 0,
    this.trailingOverlap = 0,
  });

  /// Content below the indicators; remains mounted across visibility changes.
  final Widget child;

  /// Main-axis direction of the owning PullRefresh.
  final AxisDirection axisDirection;
  Axis get _axis => axisDirectionToAxis(axisDirection);
  bool get _headerLeading =>
      axisDirection == AxisDirection.down ||
      axisDirection == AxisDirection.right;

  /// Header presentation and geometry for this frame.
  final IndicatorPresentation header;

  /// Footer presentation and geometry for this frame.
  final IndicatorPresentation footer;

  /// True while the header is the active pulled edge.
  final bool pullDown;

  /// Damped visual distance applied to content movement.
  final double contentOffset;

  /// Native overscroll already applied by the child scroll view.
  final double nativeOverscroll;

  /// Overlap inset already occupied by a pinned NestedScrollView header.
  final double leadingOverlap;

  /// Overlap inset already occupied by a pinned header on the trailing edge.
  final double trailingOverlap;

  Widget _buildIndicator(BuildContext context, bool isHeader) {
    final leading = isHeader == _headerLeading;
    final presentation = isHeader ? header : footer;
    final indicator = presentation.indicator;
    final state = presentation.state;
    final content = Builder(
      builder: (context) => indicator.build(context, state),
    );
    final reveal = (presentation.behindContent
        ? math.max(contentOffset, nativeOverscroll)
        : double.infinity);
    final geometry = presentation.geometry;
    return Positioned.fill(
      key: ValueKey(isHeader),
      top: _axis == Axis.vertical && leading ? leadingOverlap : 0,
      bottom: _axis == Axis.vertical && !leading ? trailingOverlap : 0,
      left: _axis == Axis.horizontal && leading ? leadingOverlap : 0,
      right: _axis == Axis.horizontal && !leading ? trailingOverlap : 0,
      child: ClipRect(
        clipper: _IndicatorRevealClipper(leading, reveal, _axis),
        child: IndicatorViewport(
          isHeader: isHeader,
          axisDirection: axisDirection,
          // The rear layer is uncovered at the edge before following content.
          geometry: presentation.behindContent
              ? (
                  position: math.max(0.0, geometry.position),
                  extent: geometry.extent,
                )
              : geometry,
          child: content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var translation = 0.0;
    final movesContent = contentOffset > 0;
    final forward = pullDown == _headerLeading;
    if (movesContent) {
      translation =
          math.max(0, contentOffset - nativeOverscroll) * (forward ? 1 : -1);
    }
    final rearIndicators = <Widget>[];
    final frontIndicators = <Widget>[];
    for (final isHeader in [true, false]) {
      final presentation = isHeader ? header : footer;
      if (presentation.visible) {
        (presentation.behindContent ? rearIndicators : frontIndicators).add(
          _buildIndicator(context, isHeader),
        );
      }
    }
    return ClipRect(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          ...rearIndicators,
          Transform.translate(
            key: const ValueKey('pull-refresh-content'),
            offset: _axis == Axis.vertical
                ? Offset(0, translation)
                : Offset(translation, 0),
            child: ClipRect(
              clipper: _ContentClipper(
                _axis,
                movesContent
                    ? leadingOverlap + (forward ? nativeOverscroll : 0)
                    : 0,
                movesContent
                    ? trailingOverlap + (forward ? 0 : nativeOverscroll)
                    : 0,
              ),
              child: RepaintBoundary(child: child),
            ),
          ),
          ...frontIndicators,
        ],
      ),
    );
  }
}

// Clip before translating so an opaque nested body cannot cover the indicator.
class _ContentClipper extends CustomClipper<Rect> {
  const _ContentClipper(this.axis, this.leading, this.trailing);
  final Axis axis;
  final double leading;
  final double trailing;

  @override
  Rect getClip(Size size) {
    final extent = axis == Axis.vertical ? size.height : size.width;
    final start = math.min(leading, extent);
    final end = math.max(start, extent - trailing);
    return axis == Axis.vertical
        ? Rect.fromLTRB(0, start, size.width, end)
        : Rect.fromLTRB(start, 0, end, size.height);
  }

  @override
  bool shouldReclip(_ContentClipper oldClipper) =>
      axis != oldClipper.axis ||
      leading != oldClipper.leading ||
      trailing != oldClipper.trailing;
}

// Limit the revealed band even when the content itself is transparent.
class _IndicatorRevealClipper extends CustomClipper<Rect> {
  const _IndicatorRevealClipper(this.leading, this.extent, this.axis);
  final bool leading;
  final double extent;
  final Axis axis;

  @override
  Rect getClip(Size size) {
    final length = axis == Axis.vertical ? size.height : size.width;
    final revealed = extent.clamp(0.0, length);
    final start = leading ? 0.0 : length - revealed;
    return axis == Axis.vertical
        ? Rect.fromLTWH(0, start, size.width, revealed)
        : Rect.fromLTWH(start, 0, revealed, size.height);
  }

  @override
  bool shouldReclip(_IndicatorRevealClipper oldClipper) =>
      leading != oldClipper.leading ||
      extent != oldClipper.extent ||
      axis != oldClipper.axis;
}
