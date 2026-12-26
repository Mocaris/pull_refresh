import 'indicator_style_layout.dart';

/// Keeps the indicator at the edge and leaves content in place.
class FixedIndicatorLayout extends IndicatorStyleLayout {
  const FixedIndicatorLayout();

  @override
  bool get movesContent => false;

  @override
  bool showDuringDrag(double distance) => distance > 0;

  @override
  IndicatorGeometry geometry(double offset, double extent) =>
      (position: 0, extent: extent);
}
