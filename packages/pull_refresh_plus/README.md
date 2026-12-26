# pull_refresh_plus

Gesture-driven pull-to-refresh and load-more for Flutter. Works with static
content, lists, custom scroll views, and `NestedScrollView` without replacing
the child's controller, scroll physics, or gesture recognizers.

## Features

- Pull to refresh at the scroll start and pull to load at the scroll end
- Works with static widgets, `ListView`, `GridView`, `SingleChildScrollView`,
  `CustomScrollView`, and `NestedScrollView`
- Vertical and horizontal scrolling, `reverse`, RTL, and safe-area handling
- Independent Header and Footer configuration
- Ten built-in indicator styles plus subclassable custom indicators
- Three motion styles (`fixed`, `follow`, `unFollow`) and three layout positions
  (`above`, `behind`, `custom`)
- `PullRefreshController` for programmatic refresh/load, no-more reset,
  controlled task finishing, and state listening
- Independent trigger distances and trigger modes per edge
- Optional automatic loading near the end of a scroll chain
- Haptic feedback when a pull reaches the trigger distance
- Header secondary (two-level) page
- Built-in English and Chinese labels with accessibility actions
- Optional locking of child scrolling during pull/task lifecycles

## Installation

Requires Flutter 3.38.10 or newer and Dart 3.10.9 or newer.

```yaml
dependencies:
  pull_refresh_plus: ^0.1.0
```

```dart
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
```

## Quick start

```dart
PullRefresh(
  onRefresh: () async {
    await reload();
    return PullRefreshResult.success;
  },
  onLoad: () async {
    final hasNextPage = await loadNextPage();
    return hasNextPage
        ? PullRefreshResult.success
        : PullRefreshResult.noMore;
  },
  child: const Center(child: Text('Content')),
)
```

When a callback is `null`, the corresponding direction is disabled.

## Callback results

Callbacks may return `PullRefreshResult`, `void`/`null`, or a `Future` of
either.

| Result | Meaning |
| --- | --- |
| `PullRefreshResult.success` | Task succeeded |
| `PullRefreshResult.failure` | Business failure; reports no exception |
| `PullRefreshResult.noMore` | Loading only; locks further loading |
| `PullRefreshResult.none` | No success/failure result; lifecycle and retraction still run |

Legacy `void` / `Future<void>` callbacks are treated as success. Returning
`noMore` from `onRefresh` is treated as failure. Uncaught exceptions are
reported to Flutter's error handler and enter the failure result.

`hasMore: false` always disables loading. A successful refresh clears the
internal `noMore` lock, but does not override `hasMore: false`. Use
`controller.resetNoMore()` to clear the result-driven lock explicitly.

## Header and Footer

Configure either edge independently:

```dart
PullRefresh(
  onRefresh: reload,
  onLoad: loadNextPage,
  hasMore: hasMore,
  header: const PullClassicHeader(
    style: PullRefreshStyle.follow,
    processingStyle: PullRefreshStyle.fixed,
    extent: 64,
    completeDuration: Duration(milliseconds: 400),
  ),
  footer: const PullClassicFooter(
    style: PullRefreshStyle.follow,
    position: IndicatorPosition.behind,
    visibility: PullRefreshVisibility.always,
  ),
  child: content,
)
```

### Motion styles

| `PullRefreshStyle` | Behavior |
| --- | --- |
| `fixed` | Indicator stays at the edge; content stays in place |
| `follow` | Indicator moves with the pulled content |
| `unFollow` | Follows until fully revealed, then stays at the edge |

`processingStyle` defaults to `style` and is used while a task runs and its
result is shown.

### Layout positions

| `IndicatorPosition` | Behavior |
| --- | --- |
| `above` | Paints above the child |
| `behind` | Paints behind the child, clipped to the revealed edge area |
| `custom` | Does not build a local indicator; build it externally from controller state |

### Visibility

`PullRefreshVisibility` controls when the indicator or footer is shown:
`onDrag`, `processing`, `always`, `hidden`, and `contentEmpty` (always while
the content cannot scroll, otherwise `onDrag`).

## Built-in indicators

Each appearance provides a `Pull...Header` and `Pull...Footer` class.
When `PullRefresh.header` or `footer` is omitted, the nearest
`PullRefreshConfiguration` supplies the indicator; without a configuration the
defaults are `PullClassicHeader` and `PullClassicFooter`.

- `PullClassicHeader` / `PullClassicFooter`
- `PullMaterialHeader` / `PullMaterialFooter`
- `PullCupertinoHeader` / `PullCupertinoFooter`
- `PullBezierHeader` / `PullBezierFooter`
- `PullBezierCircleHeader` / `PullBezierCircleFooter`
- `PullWaterDropHeader` / `PullWaterDropFooter`
- `PullWaterDropMaterialHeader` / `PullWaterDropMaterialFooter`
- `PullPhoenixHeader` / `PullPhoenixFooter` — vertical only
- `PullTaurusHeader` / `PullTaurusFooter` — vertical only
- `PullDeliveryHeader` / `PullDeliveryFooter` — vertical only

```dart
PullRefresh(
  onRefresh: reload,
  header: const PullMaterialHeader(),
  footer: const PullClassicFooter(),
  child: content,
)
```

All built-in indicators support `style`, `processingStyle`, `position`,
`visibility`, `extent`, `completeDuration`, `onStart`, `onEnd`, `color`
where applicable, and the common trigger/layout options. See
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for visual-source attribution.

## Custom indicators

`PullRefreshIndicator`, `PullRefreshHeader` and `PullRefreshFooter` are
abstract and have no `builder` parameter. Subclass one of them and override
`build` to render a custom appearance; the built-in `Pull*Header` /
`Pull*Footer` classes are concrete subclasses.

```dart
class MyHeader extends PullRefreshIndicator {
  const MyHeader() : super(style: PullRefreshStyle.follow);

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) {
    return Center(child: Text(state.label));
  }
}

PullRefresh(
  header: const MyHeader(),
  onRefresh: reload,
  child: content,
)
```

## Controller

```dart
final controller = PullRefreshController();

PullRefresh(
  controller: controller,
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
)
```

A controller binds to one mounted `PullRefresh`; dispose it with the page.

```dart
await controller.callRefresh();
await controller.callLoad();
controller.resetNoMore();
await controller.openHeaderSecondary();
await controller.closeHeaderSecondary();

controller.addListener(() {
  final header = controller.headerState;
  final footer = controller.footerState;
  // Inspect phase, result, noMore, offset, visualOffset, etc.
});
```

For controlled finishing, enable `controlFinishRefresh` / `controlFinishLoad`
on the controller. The callback's return value is ignored and the task stays in
`processing` until `finishRefresh([result])` / `finishLoad([result])` is
called. Disposing the widget aborts pending controlled tasks with `none`.

```dart
final controller = PullRefreshController(
  controlFinishRefresh: true,
  controlFinishLoad: true,
);

PullRefresh(
  controller: controller,
  onRefresh: () async {
    await reload();
    controller.finishRefresh(); // or finishRefresh(PullRefreshResult.failure)
  },
  onLoad: () async {
    await loadNextPage();
    controller.finishLoad(PullRefreshResult.noMore);
  },
  child: content,
)
```

## Lifecycle and hooks

Pull indicators go through `ready → processing → result → ending →
retracting → idle`; dragging uses `drag` / `armed`. `PullRefreshIndicatorState`
exposes `phase`, `result`, `noMore`, `offset`, `visualOffset`, `progress`,
`label`, and related fields.

`onStart` runs before the task callback, and `onEnd` runs after the result
dwell and before retraction. Both may return a `Future`; animation controllers
should use `.orCancel` and be disposed by their owner. The task lock covers
`ready` through `ending`.

## Automatic loading and triggers

```dart
PullRefresh(
  autoLoadDistance: 120,
  header: const PullClassicHeader(
    triggerDistance: 70,
    triggerMode: PullRefreshTriggerMode.onEdge,
    triggerWhenReach: true,
  ),
  footer: const PullClassicFooter(triggerDistance: 100),
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
)
```

- `triggerDistance` is finger distance beyond the scroll boundary, plus the
  edge's safe-area offset.
- `triggerMode: anywhere` allows continuous drags from inside the scroll chain;
  `onEdge` requires the press to start while the chain is at the boundary.
- `triggerWhenReach: true` starts the task as soon as the threshold is crossed.
- `autoLoadDistance` checks visible same-axis scroll chains and triggers once
  per boundary entry. It also observes ballistic and programmatic scrolling;
  static non-scrollable content does not auto-load.
- Pulling and loading share one task lock, so they do not run in parallel.

## Haptics

```dart
PullRefresh(
  header: const PullClassicHeader(haptic: PullRefreshHaptic.mediumImpact),
  footer: const PullClassicFooter(haptic: PullRefreshHaptic.lightImpact),
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
)
```

Available values: `none`, `selectionClick`, `lightImpact`, `mediumImpact`,
`heavyImpact`, `vibrate`. Haptics fire once when a user pull reaches the
threshold; programmatic, initial, automatic, and accessibility-triggered tasks
do not vibrate.

## Child scroll locking

`allowChildScrollWhileProcessing` defaults to `true`, preserving the child's
own scrolling while a task runs. Set it to `false` to absorb child drags and
scroll-wheel input from the start of a pull through retraction; taps still
reach the child. Reversing an active pull cancels the pull instead of
simultaneously scrolling the child.

```dart
PullRefresh(
  allowChildScrollWhileProcessing: false,
  onRefresh: reload,
  onLoad: loadNextPage,
  child: ListView.builder(...),
)
```

## Secondary (two-level) page

```dart
PullRefresh(
  onRefresh: reload,
  secondaryHeader: PullRefreshSecondary(
    triggerDistance: 160,
    extent: 320, // omit to use the viewport dimension
    closeTriggerDistance: 70,
    builder: (context, state) => switch (state.phase) {
      PullRefreshSecondaryPhase.armed => const Center(child: Text('Release')),
      _ => const Center(child: Text('Secondary page')),
    },
  ),
  child: content,
)
```

Pull past `triggerDistance` and release to open the Header secondary page
instead of refreshing. While open, its content can scroll independently and
the panel retracts by dragging along the main axis. System back first closes
the secondary page.

## Configuration subtree and localization

`PullRefreshConfiguration` supplies defaults to descendant `PullRefresh`
widgets without mutable global state. Explicit values on `PullRefresh` win;
nested configurations replace the complete set of defaults.

```dart
PullRefreshConfiguration(
  header: const PullClassicHeader(),
  footer: const PullClassicFooter(),
  physics: const PullRefreshPhysics(dragFactor: .45),
  child: app,
)
```

Register `PullRefreshLocalizations` for built-in English and Chinese labels:

```dart
MaterialApp(
  localizationsDelegates: const [
    PullRefreshLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
  ],
  supportedLocales: PullRefreshLocalizations.supportedLocales,
  home: PullRefresh(onRefresh: reload, child: content),
)
```

Without the delegate, labels fall back to Chinese. Use `labelBuilder`,
`refreshSemanticLabel`, or `loadSemanticLabel` to override individual pages.

## Physics and layout

`PullRefreshPhysics` controls the damped visual movement of the indicator and
content; it does not replace the child's `ScrollPhysics`. When omitted on
`PullRefresh`, the nearest `PullRefreshConfiguration.physics` is used, falling
back to the default `PullRefreshPhysics`.

```dart
PullRefresh(
  physics: const PullRefreshPhysics(
    dragFactor: .52,
    maxOverOffset: 160,
    spring: SpringDescription(mass: .5, stiffness: 100, damping: 16),
  ),
  ...
)
```

`headerMaxOverOffset` and `footerMaxOverOffset` override `maxOverOffset` per
edge. Native child overscroll is compensated so the visual offset is not
applied twice.

## NestedScrollView and hit regions

Wrap `NestedScrollView` in `PullRefresh`, or place `PullRefresh` inside
`NestedScrollView.body`. The hit scroll chain and active inner scroll positions
are checked before triggering refresh or load. Hidden offstage tabs do not
block the active tab.

Same-axis child drag widgets take precedence over refresh. Use
`PullRefreshIgnore` to exclude custom drag regions or recognizers:

```dart
PullRefresh(
  onRefresh: reload,
  child: Column(
    children: [
      PullRefreshIgnore(child: customDragControl),
      Expanded(child: content),
    ],
  ),
)
```

## Platform notes and limitations

- Native WebViews / platform views without a Flutter `ScrollPosition` are not
  supported as scroll chains.
- Phoenix, Taurus, and Delivery appearances only support vertical scrolling.
- The Classic appearance implements the core arrow/spinner/label flow; some
  upstream configuration and transition effects are not included.
- Locator / sliver-placeholder indicator positioning is not implemented; use
  `IndicatorPosition` and `PullRefreshStyle` instead.
- Refresh and load share one task lock and execute sequentially.
- Drag/semantics operations are supported; native platforms should be
  visually checked on real devices for final polish.

## Verification

Run package tests:

```sh
flutter test
```

Example application (Android folder included):

```sh
cd example
flutter test
```

See [CHANGELOG.md](CHANGELOG.md) for release notes and
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for third-party source
attribution.
