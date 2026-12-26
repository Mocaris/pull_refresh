import 'package:flutter/widgets.dart';

import '../indicator/footer/classic_footer.dart';
import '../indicator/header/classic_header.dart';
import '../indicator/indicator.dart';
import 'refresh_physics.dart';
import '../secondary/secondary.dart';

/// Defaults for descendant PullRefresh widgets; explicit widget options win.
/// Nested configurations replace the complete set of defaults.
class PullRefreshConfiguration extends InheritedWidget {
  const PullRefreshConfiguration({
    super.key,
    required super.child,
    this.header = const PullClassicHeader(),
    this.footer = const PullClassicFooter(),
    this.physics = const PullRefreshPhysics(),
    this.labelBuilder,
    this.refreshSemanticLabel,
    this.loadSemanticLabel,
    this.secondaryHeader,
  });

  /// Default header appearance for descendants.
  final PullRefreshIndicator header;

  /// Default footer appearance for descendants.
  final PullRefreshIndicator footer;

  /// Default pull physics for descendants.
  final PullRefreshPhysics physics;

  /// Default header two-level page configuration for descendants.
  final PullRefreshSecondary? secondaryHeader;

  /// Return null to use state.defaultLabel. Does not add text to an appearance.
  final PullRefreshLabelBuilder? labelBuilder;

  /// Default accessibility action label for refresh.
  final String? refreshSemanticLabel;

  /// Default accessibility action label for load more.
  final String? loadSemanticLabel;

  /// Looks up the nearest configuration, or null when none is installed.
  static PullRefreshConfiguration? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PullRefreshConfiguration>();

  @override
  bool updateShouldNotify(PullRefreshConfiguration oldWidget) =>
      header != oldWidget.header ||
      footer != oldWidget.footer ||
      physics != oldWidget.physics ||
      labelBuilder != oldWidget.labelBuilder ||
      refreshSemanticLabel != oldWidget.refreshSemanticLabel ||
      loadSemanticLabel != oldWidget.loadSemanticLabel ||
      secondaryHeader != oldWidget.secondaryHeader;
}
