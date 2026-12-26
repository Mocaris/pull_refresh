import '../indicator.dart';
import 'fixed_indicator_layout.dart';
import 'follow_indicator_layout.dart';
import 'indicator_style_layout.dart';
import 'unfollow_indicator_layout.dart';

export 'indicator_style_layout.dart';

IndicatorStyleLayout indicatorStyleLayout(PullRefreshStyle style) =>
    switch (style) {
      PullRefreshStyle.fixed => const FixedIndicatorLayout(),
      PullRefreshStyle.follow => const FollowIndicatorLayout(),
      PullRefreshStyle.unFollow => const UnFollowIndicatorLayout(),
    };
