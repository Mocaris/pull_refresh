/// Indicator position and extent along the main axis.
typedef IndicatorGeometry = ({double position, double extent});

/// Geometry rules for one pull motion style.
abstract class IndicatorStyleLayout {
  const IndicatorStyleLayout();

  /// Whether a pull of this style translates the child content.
  bool get movesContent;

  /// Whether the indicator is visible for a finger [distance].
  bool showDuringDrag(double distance) => true;

  /// Resolves edge-relative position and extent from pull [offset].
  IndicatorGeometry geometry(double offset, double extent);
}
