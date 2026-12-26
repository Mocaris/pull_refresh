import 'package:flutter/physics.dart';

/// Physics for the translated content, independent of the child's scroll physics.
class PullRefreshPhysics {
  const PullRefreshPhysics({
    this.dragFactor = .52,
    this.spring,
    this.maxOverOffset = double.infinity,
    this.headerMaxOverOffset,
    this.footerMaxOverOffset,
  }) : assert(dragFactor > 0 && dragFactor < double.infinity),
       assert(maxOverOffset > 0),
       assert(headerMaxOverOffset == null || headerMaxOverOffset > 0),
       assert(footerMaxOverOffset == null || footerMaxOverOffset > 0);

  /// Multiplier applied to finger distance before the resistance curve.
  final double dragFactor;

  /// Optional spring used to settle the indicator/content back into place;
  /// null uses the platform-like BouncingScrollPhysics spring.
  final SpringDescription? spring;

  /// Maximum visual pull distance; the finger-distance threshold is unchanged.
  /// Used by both edges unless an edge-specific limit is set.
  final double maxOverOffset;

  /// Maximum visual pull distance for the header (refresh) edge only.
  final double? headerMaxOverOffset;

  /// Maximum visual pull distance for the footer (load) edge only.
  final double? footerMaxOverOffset;

  /// Resolves the maximum visual offset for one edge.
  double maxOffset(bool isHeader) =>
      (isHeader ? headerMaxOverOffset : footerMaxOverOffset) ?? maxOverOffset;
}
