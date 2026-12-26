import 'package:flutter/widgets.dart';

import 'indicator_style_layout.dart';

/// Both edges share clipping and direction; each style supplies its geometry.
/// Positions and clips one indicator appearance inside its geometry.
class IndicatorViewport extends StatelessWidget {
  const IndicatorViewport({
    super.key,
    required this.isHeader,
    this.axisDirection = AxisDirection.down,
    required this.geometry,
    required this.child,
  });

  final bool isHeader;
  final AxisDirection axisDirection;
  bool get _vertical => axisDirectionToAxis(axisDirection) == Axis.vertical;
  bool get _leading =>
      isHeader ==
      (axisDirection == AxisDirection.down ||
          axisDirection == AxisDirection.right);
  final IndicatorGeometry geometry;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ClipRect(
      child: Stack(
        children: [
          Positioned(
            top: _vertical ? (_leading ? geometry.position : null) : 0,
            bottom: _vertical ? (_leading ? null : geometry.position) : 0,
            left: _vertical ? 0 : (_leading ? geometry.position : null),
            right: _vertical ? 0 : (_leading ? null : geometry.position),
            height: _vertical ? geometry.extent : null,
            width: _vertical ? null : geometry.extent,
            child: Semantics(liveRegion: true, child: child),
          ),
        ],
      ),
    ),
  );
}
