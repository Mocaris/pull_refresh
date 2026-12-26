## 0.1.0

* Initial release of `pull_refresh_plus`.
* Pull-to-refresh and pull-to-load for static content, scroll views and `NestedScrollView`.
* Independent Header/Footer configuration, built-in indicators, custom builders and lifecycle hooks.
* `PullRefreshController`, controlled finish, automatic loading, haptics, secondary page, localization and safe-area/physics options.
* Minimum supported SDK is now Dart 3.10.9 and Flutter 3.38.10.
* Removed `builder` from `PullRefreshIndicator`, `PullRefreshHeader` and `PullRefreshFooter`. All three are now abstract; subclass them and implement `build` for custom appearances.
* Removed the default card indicator (`DefaultPullIndicator`); default Header/Footer use `PullClassicHeader` / `PullClassicFooter`.
* Default Header/Footer appearance is now Classic; omit `header`/`footer` on `PullRefresh` to inherit from `PullRefreshConfiguration`, and omit `physics` to inherit from it as well.
* Added `allowChildScrollWhileProcessing` to lock child scrolling during task lifecycles and reversed pulls.
* Fixed nested `NestedScrollView` header drags scrolling inner lists before arming refresh.
