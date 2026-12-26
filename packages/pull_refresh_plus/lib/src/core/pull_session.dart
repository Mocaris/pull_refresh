import 'package:flutter/widgets.dart';

import '../indicator/footer/classic_footer.dart';
import '../indicator/header/classic_header.dart';
import '../indicator/indicator.dart';
import '../core/configuration.dart';
import 'localizations.dart';
import 'refresh_physics.dart';
import '../secondary/secondary.dart';

/// Snapshot of edge/state inputs resolved once per pull gesture or task.
class PullRefreshSession {
  const PullRefreshSession({
    required this.header,
    required this.footer,
    required this.onRefresh,
    required this.onLoad,
    required this.axisDirection,
    required this.triggerDistance,
    required this.physics,
    required this.headerSafeOffset,
    required this.footerSafeOffset,
    this.labelBuilder,
    this.localizations,
    this.secondaryHeader,
  });

  /// Edge appearance for the header.
  final PullRefreshIndicator header;

  /// Edge appearance for the footer.
  final PullRefreshIndicator footer;

  /// Refresh callback captured at session start.
  final PullRefreshCallback? onRefresh;

  /// Load callback captured at session start.
  final PullRefreshCallback? onLoad;

  /// Resolved main-axis direction including reverse and Directionality.
  final AxisDirection axisDirection;

  /// Container-level finger trigger distance before safe-area adjustment.
  final double triggerDistance;

  /// Pull physics captured for this session.
  final PullRefreshPhysics physics;

  /// Leading safe-area inset for the header edge.
  final double headerSafeOffset;

  /// Trailing safe-area inset for the footer edge.
  final double footerSafeOffset;

  /// Resolves the label builder captured for this session.
  final PullRefreshLabelBuilder? labelBuilder;

  /// Localization snapshot captured for this session.
  final PullRefreshLocalizations? localizations;

  /// Optional secondary header configuration captured for this session.
  final PullRefreshSecondary? secondaryHeader;

  /// Safe-area inset for the requested edge.
  double safeOffset(bool isHeader) =>
      isHeader ? headerSafeOffset : footerSafeOffset;

  /// Finger trigger distance including the edge's safe-area offset.
  double threshold(bool isHeader) =>
      (indicator(isHeader).triggerDistance ?? triggerDistance) +
      safeOffset(isHeader);

  /// Returns the configured indicator for the requested edge.
  PullRefreshIndicator indicator(bool isHeader) => isHeader ? header : footer;

  /// Returns the configured task callback for the requested edge.
  PullRefreshCallback? callback(bool isHeader) => isHeader ? onRefresh : onLoad;
}

/// Resolves one immutable operation snapshot from widget, subtree and device.
PullRefreshSession resolvePullRefreshSession({
  required BuildContext context,
  required PullRefreshIndicator? header,
  required PullRefreshIndicator? footer,
  required PullRefreshPhysics? physics,
  required PullRefreshCallback? onRefresh,
  required PullRefreshCallback? onLoad,
  required double defaultTriggerDistance,
  required PullRefreshLabelBuilder? labelBuilder,
  required PullRefreshSecondary? secondaryHeader,
  required Axis scrollDirection,
  required bool reverse,
  required PullRefreshLocalizations? localizations,
}) {
  final defaults = PullRefreshConfiguration.maybeOf(context);
  final resolvedHeader =
      header ?? defaults?.header ?? const PullClassicHeader();
  final resolvedFooter =
      footer ?? defaults?.footer ?? const PullClassicFooter();
  final direction = getAxisDirectionFromAxisReverseAndDirectionality(
    context,
    scrollDirection,
    reverse,
  );
  final secondary = secondaryHeader ?? defaults?.secondaryHeader;
  assert(
    secondary == null ||
        secondary.triggerDistance >
            (resolvedHeader.triggerDistance ?? defaultTriggerDistance),
    'Secondary triggerDistance must be greater than the header threshold.',
  );
  assert(
    secondary == null || !resolvedHeader.triggerWhenReach,
    'Secondary header requires release-triggered refresh.',
  );
  final padding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
  final (headerPadding, footerPadding) = switch (direction) {
    AxisDirection.down => (padding.top, padding.bottom),
    AxisDirection.up => (padding.bottom, padding.top),
    AxisDirection.right => (padding.left, padding.right),
    AxisDirection.left => (padding.right, padding.left),
  };
  return PullRefreshSession(
    header: resolvedHeader,
    footer: resolvedFooter,
    onRefresh: onRefresh,
    onLoad: onLoad,
    triggerDistance: defaultTriggerDistance,
    physics: physics ?? defaults?.physics ?? const PullRefreshPhysics(),
    labelBuilder: labelBuilder ?? defaults?.labelBuilder,
    localizations: localizations,
    secondaryHeader: secondary,
    headerSafeOffset: resolvedHeader.safeArea ? headerPadding : 0,
    footerSafeOffset: resolvedFooter.safeArea ? footerPadding : 0,
    axisDirection: direction,
  );
}
