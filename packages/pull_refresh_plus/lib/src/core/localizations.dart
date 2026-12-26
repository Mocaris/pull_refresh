import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../indicator/indicator_state.dart';
import '../indicator/indicator_types.dart';

/// Built-in labels for [PullRefreshIndicatorState.defaultLabel] and semantics.
///
/// Register [delegate] and use [supportedLocales] in your app to localize
/// without building a custom `labelBuilder`; an explicit label builder or
/// semantic label still wins.
class PullRefreshLocalizations {
  const PullRefreshLocalizations(this.locale);

  /// Locale bundled with this localization instance.
  final Locale locale;

  /// Locale delegate to register on MaterialApp/CupertinoApp.
  static const LocalizationsDelegate<PullRefreshLocalizations> delegate =
      _PullRefreshLocalizationsDelegate();

  /// Locales with bundled labels.
  static const List<Locale> supportedLocales = [Locale('en'), Locale('zh')];

  /// Chinese fallback used when no delegate is installed.
  static const PullRefreshLocalizations zh = PullRefreshLocalizations(
    Locale('zh'),
  );

  /// Looks up installed localizations, or null when the delegate is absent.
  static PullRefreshLocalizations? maybeOf(BuildContext context) =>
      Localizations.of<PullRefreshLocalizations>(
        context,
        PullRefreshLocalizations,
      );

  /// Returns installed localizations or the built-in Chinese fallback.
  static PullRefreshLocalizations of(BuildContext context) =>
      maybeOf(context) ?? zh;

  bool get _english => locale.languageCode == 'en';

  String _t(String chinese, String english) => _english ? english : chinese;

  /// Accessibility action label for refreshing.
  String get refreshSemanticLabel => _t('刷新', 'Refresh');

  /// Accessibility action label for loading more.
  String get loadSemanticLabel => _t('加载更多', 'Load more');

  /// Resolves the localized label for one indicator state.
  String label(PullRefreshIndicatorState state) {
    final isHeader = state.isHeader;
    if (state.noMore && state.result != PullRefreshResult.failure) {
      return _t('没有更多数据', 'No more data');
    }
    if (state.phase == PullRefreshPhase.result ||
        state.phase == PullRefreshPhase.ending ||
        state.phase == PullRefreshPhase.retracting) {
      switch (state.result) {
        case PullRefreshResult.success:
          return isHeader
              ? _t('刷新成功', 'Refresh succeeded')
              : _t('加载成功', 'Load succeeded');
        case PullRefreshResult.failure:
          return isHeader
              ? _t('刷新失败', 'Refresh failed')
              : _t('加载失败', 'Load failed');
        case PullRefreshResult.noMore:
          return _t('没有更多数据', 'No more data');
        case PullRefreshResult.none:
          break;
      }
    }
    return switch (state.phase) {
      PullRefreshPhase.armed =>
        isHeader
            ? _t('松开刷新', 'Release to refresh')
            : _t('松开加载', 'Release to load'),
      PullRefreshPhase.ready =>
        isHeader ? _t('准备刷新', 'Ready to refresh') : _t('准备加载', 'Ready to load'),
      PullRefreshPhase.processing =>
        isHeader ? _t('正在刷新', 'Refreshing...') : _t('正在加载', 'Loading...'),
      _ => _directionLabel(state.axisDirection, isHeader),
    };
  }

  String _directionLabel(AxisDirection direction, bool isHeader) {
    if (direction == AxisDirection.down || direction == AxisDirection.up) {
      if (isHeader) {
        return direction == AxisDirection.down
            ? _t('下拉刷新', 'Pull to refresh')
            : _t('上拉刷新', 'Pull up to refresh');
      }
      return direction == AxisDirection.down
          ? _t('上拉加载', 'Pull up to load')
          : _t('下拉加载', 'Pull down to load');
    }
    if (isHeader) {
      return direction == AxisDirection.right
          ? _t('右拉刷新', 'Pull right to refresh')
          : _t('左拉刷新', 'Pull left to refresh');
    }
    return direction == AxisDirection.right
        ? _t('左拉加载', 'Pull left to load')
        : _t('右拉加载', 'Pull right to load');
  }
}

class _PullRefreshLocalizationsDelegate
    extends LocalizationsDelegate<PullRefreshLocalizations> {
  const _PullRefreshLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'zh';

  @override
  Future<PullRefreshLocalizations> load(Locale locale) =>
      SynchronousFuture(PullRefreshLocalizations(locale));

  @override
  bool shouldReload(_PullRefreshLocalizationsDelegate old) => false;
}
