import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';
import 'package:pull_refresh_plus/src/indicator/indicator_layout.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Future<TestGesture> _drag(
  WidgetTester tester,
  double distance, {
  Axis axis = Axis.vertical,
}) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(
    axis == Axis.vertical ? Offset(0, distance) : Offset(distance, 0),
  );
  await tester.pump();
  return gesture;
}

Future<void> _pull(WidgetTester tester, double distance) async {
  final gesture = await _drag(tester, distance);
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _list(
  ScrollController controller, {
  Axis axis = Axis.vertical,
  bool reverse = false,
}) => ListView.builder(
  controller: controller,
  scrollDirection: axis,
  reverse: reverse,
  itemExtent: 50,
  itemCount: 60,
  itemBuilder: (_, index) => Text('item $index'),
);

Widget _indicatorText(BuildContext context, PullRefreshIndicatorState state) =>
    Text(state.label);

void main() {
  for (final axis in Axis.values) {
    testWidgets(
      'idle snapshots update both edges and task snapshots freeze padding: $axis',
      (tester) async {
        final controller = PullRefreshController();
        addTearDown(controller.dispose);
        final pending = Completer<PullRefreshResult>();
        late StateSetter update;
        var padding = const EdgeInsets.fromLTRB(10, 20, 30, 40);
        var reverse = false;
        var footerSafe = true;
        await _mount(
          tester,
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return MediaQuery(
                data: MediaQueryData(padding: padding),
                child: PullRefresh(
                  controller: controller,
                  scrollDirection: axis,
                  reverse: reverse,
                  header: const TestHeader(builder: _indicatorText),
                  footer: TestFooter(
                    builder: _indicatorText,
                    safeArea: footerSafe,
                  ),
                  onRefresh: () => pending.future,
                  onLoad: () => PullRefreshResult.none,
                  child: const SizedBox.expand(),
                ),
              );
            },
          ),
        );
        expect(
          controller.headerState!.safeOffset,
          axis == Axis.vertical ? 20 : 10,
        );
        expect(
          controller.footerState!.safeOffset,
          axis == Axis.vertical ? 40 : 30,
        );
        update(() {
          padding = const EdgeInsets.fromLTRB(14, 24, 34, 44);
          reverse = true;
          footerSafe = false;
        });
        await tester.pumpAndSettle();
        final direction = axis == Axis.vertical
            ? AxisDirection.up
            : AxisDirection.left;
        final safeOffset = axis == Axis.vertical ? 44.0 : 34.0;
        expect(controller.headerState!.axisDirection, direction);
        expect(controller.headerState!.safeOffset, safeOffset);
        expect(controller.headerState!.triggerDistance, 80 + safeOffset);
        expect(controller.footerState!.safeOffset, 0);
        final task = controller.callRefresh();
        await tester.pumpAndSettle();
        expect(controller.headerState!.phase, PullRefreshPhase.processing);
        update(() {
          padding = const EdgeInsets.fromLTRB(18, 28, 38, 48);
          reverse = false;
          footerSafe = true;
        });
        await tester.pumpAndSettle();
        expect(controller.headerState!.axisDirection, direction);
        expect(controller.headerState!.safeOffset, safeOffset);
        expect(controller.footerState!.axisDirection, direction);
        expect(controller.footerState!.safeOffset, 0);
        pending.complete(PullRefreshResult.none);
        await tester.pumpAndSettle();
        await task;
        expect(controller.headerState!.phase, PullRefreshPhase.idle);
        expect(
          controller.headerState!.safeOffset,
          axis == Axis.vertical ? 28 : 18,
        );
        expect(
          controller.footerState!.safeOffset,
          axis == Axis.vertical ? 48 : 38,
        );
        expect(
          controller.headerState!.axisDirection,
          axis == Axis.vertical ? AxisDirection.down : AxisDirection.right,
        );
      },
    );

    testWidgets(
      'automatic and controller loads share a boundary through failure and noMore: $axis',
      (tester) async {
        final controller = PullRefreshController();
        final scroll = ScrollController();
        addTearDown(controller.dispose);
        addTearDown(scroll.dispose);
        var loads = 0;
        var starts = 0;
        var ends = 0;
        await _mount(
          tester,
          PullRefresh(
            controller: controller,
            scrollDirection: axis,
            autoLoadDistance: 60,
            footer: TestFooter(
              builder: _indicatorText,
              onStart: (_) {
                starts++;
              },
              onEnd: (_) {
                ends++;
              },
            ),
            onLoad: () => switch (++loads) {
              1 => PullRefreshResult.failure,
              2 => PullRefreshResult.noMore,
              _ => PullRefreshResult.success,
            },
            child: _list(scroll, axis: axis),
          ),
        );
        await tester.pumpAndSettle();
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(loads, 1);
        expect(controller.footerState!.noMore, isFalse);
        scroll.jumpTo(scroll.position.maxScrollExtent - 20);
        await tester.pumpAndSettle();
        expect(loads, 1);
        final task = controller.callLoad();
        await tester.pumpAndSettle();
        await task;
        expect(loads, 2);
        expect(controller.footerState!.noMore, isTrue);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(loads, 2);
        controller.resetNoMore();
        scroll.jumpTo(scroll.position.maxScrollExtent - 10);
        await tester.pumpAndSettle();
        expect(loads, 3);
        expect(controller.footerState!.noMore, isFalse);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(loads, 3);
        expect(starts, loads);
        expect(ends, loads);
      },
    );
  }

  testWidgets(
    'automatic loading observes a replacement scrollable after the current task',
    (tester) async {
      final pending = Completer<PullRefreshResult>();
      late StateSetter update;
      var replacement = false;
      var loads = 0;
      await _mount(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return PullRefresh(
              autoLoadDistance: 0,
              footer: const TestFooter(
                style: PullRefreshStyle.follow,
                builder: _indicatorText,
              ),
              onLoad: () =>
                  ++loads == 1 ? pending.future : PullRefreshResult.success,
              child: ListView(
                key: ValueKey(replacement),
                children: [Text(replacement ? 'new list' : 'old list')],
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 1);
      update(() => replacement = true);
      await tester.pumpAndSettle();
      expect(find.text('new list'), findsOneWidget);
      expect(loads, 1);
      pending.complete(PullRefreshResult.success);
      await tester.pumpAndSettle();
      expect(loads, 2);
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'controller drives both tasks, listens, resets noMore and unbinds',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      var refreshes = 0;
      var loads = 0;
      final phases = <PullRefreshPhase>[];
      controller.addListener(() => phases.add(controller.headerState!.phase));
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          onRefresh: () {
            refreshes++;
            return PullRefreshResult.success;
          },
          onLoad: () {
            loads++;
            return PullRefreshResult.noMore;
          },
          child: const SizedBox.expand(),
        ),
      );
      expect(controller.headerState!.phase, PullRefreshPhase.idle);
      expect(controller.headerState!.result, PullRefreshResult.none);
      expect(controller.footerState!.result, PullRefreshResult.none);
      final load = controller.callLoad();
      await tester.pumpAndSettle();
      await load;
      expect(loads, 1);
      expect(controller.footerState!.noMore, isTrue);
      expect(controller.footerState!.result, PullRefreshResult.noMore);
      await controller.callLoad();
      expect(loads, 1);
      controller.resetNoMore();
      await tester.pump();
      expect(controller.footerState!.phase, PullRefreshPhase.idle);
      expect(controller.footerState!.result, PullRefreshResult.none);
      final nextLoad = controller.callLoad();
      await tester.pumpAndSettle();
      await nextLoad;
      expect(loads, 2);
      final refresh = controller.callRefresh();
      await tester.pumpAndSettle();
      await refresh;
      expect(refreshes, 1);
      expect(controller.footerState!.phase, PullRefreshPhase.idle);
      expect(controller.headerState!.result, PullRefreshResult.none);
      expect(controller.footerState!.result, PullRefreshResult.none);
      expect(phases, contains(PullRefreshPhase.processing));
      await _mount(tester, const SizedBox());
      expect(controller.headerState, isNull);
      await controller.callRefresh();
      expect(refreshes, 1);
    },
  );

  testWidgets(
    'controller Future waits for end hook and retraction under shared lock',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      final end = Completer<void>();
      var loads = 0;
      var completed = false;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: PullClassicHeader(
            style: PullRefreshStyle.follow,
            onEnd: (_) => end.future,
          ),
          onRefresh: () => PullRefreshResult.success,
          onLoad: () => loads++,
          child: const SizedBox.expand(),
        ),
      );
      final refresh = controller.callRefresh().then((_) => completed = true);
      await tester.pumpAndSettle();
      expect(controller.headerState!.phase, PullRefreshPhase.ending);
      expect(completed, isFalse);
      await controller.callLoad();
      expect(loads, 0);
      end.complete();
      await tester.pumpAndSettle();
      await refresh;
      expect(completed, isTrue);
      expect(controller.headerState!.phase, PullRefreshPhase.idle);
      expect(controller.headerState!.visualOffset, 0);
    },
  );

  testWidgets(
    'replacing controller detaches old owner and publishes current state',
    (tester) async {
      final first = PullRefreshController();
      final second = PullRefreshController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var refreshes = 0;
      Widget page(PullRefreshController controller) => PullRefresh(
        controller: controller,
        onRefresh: () => refreshes++,
        child: const SizedBox.expand(),
      );
      await _mount(tester, page(first));
      await _mount(tester, page(second));
      expect(first.headerState, isNull);
      expect(second.headerState!.phase, PullRefreshPhase.idle);
      await first.callRefresh();
      expect(refreshes, 0);
      final refresh = second.callRefresh();
      await tester.pumpAndSettle();
      await refresh;
      expect(refreshes, 1);
    },
  );

  testWidgets('hasMore false remains authoritative after controller reset', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        hasMore: false,
        onLoad: () => loads++,
        child: const SizedBox.expand(),
      ),
    );
    controller.resetNoMore();
    await tester.pump();
    await controller.callLoad();
    expect(loads, 0);
    expect(controller.footerState!.noMore, isTrue);
    expect(controller.footerState!.result, PullRefreshResult.none);
  });

  for (final position in IndicatorPosition.values) {
    for (final style in PullRefreshStyle.values) {
      for (final header in [true, false]) {
        testWidgets(
          'position overrides layer independently of style: $position $style header=$header',
          (tester) async {
            final controller = PullRefreshController();
            addTearDown(controller.dispose);
            var builds = 0;
            final indicator = TestHeader(
              position: position,
              style: style,
              builder: (_, state) {
                builds++;
                return Text(state.label);
              },
            );
            await _mount(
              tester,
              PullRefresh(
                controller: controller,
                header: header ? indicator : const PullClassicHeader(),
                footer: header ? const PullClassicFooter() : indicator,
                onRefresh: () {},
                onLoad: () {},
                child: const SizedBox.expand(),
              ),
            );
            final gesture = await _drag(tester, header ? 70 : -70);
            final layout = tester.widget<PullRefreshLayout>(
              find.byType(PullRefreshLayout),
            );
            final presentation = header ? layout.header : layout.footer;
            expect(
              presentation.behindContent,
              position == IndicatorPosition.behind,
            );
            expect(presentation.visible, position != IndicatorPosition.custom);
            expect(
              builds,
              position == IndicatorPosition.custom ? 0 : greaterThan(0),
            );
            final state = header
                ? controller.headerState!
                : controller.footerState!;
            expect(state.visualOffset, greaterThan(0));
            expect(
              layout.contentOffset,
              style == PullRefreshStyle.fixed ? isZero : greaterThan(0),
            );
            await gesture.up();
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }

  testWidgets('custom indicator remains external through complete lifecycle', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final pending = Completer<PullRefreshResult>();
    var starts = 0;
    var ends = 0;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: TestHeader(
          position: IndicatorPosition.custom,
          onStart: (_) => starts++,
          onEnd: (_) => ends++,
          builder: (_, _) => throw StateError('custom must not build locally'),
        ),
        onRefresh: () => pending.future,
        child: const SizedBox.expand(),
      ),
    );
    final task = controller.callRefresh();
    await tester.pumpAndSettle();
    expect(controller.headerState!.phase, PullRefreshPhase.processing);
    pending.complete(PullRefreshResult.failure);
    await tester.pumpAndSettle();
    await task;
    expect(starts, 1);
    expect(ends, 1);
  });

  testWidgets('header and footer have independent finger-distance thresholds', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        triggerDistance: 250,
        header: const PullClassicHeader(triggerDistance: 40),
        footer: const PullClassicFooter(triggerDistance: 180),
        onRefresh: () => refreshes++,
        onLoad: () => loads++,
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, 100);
    await _pull(tester, -100);
    expect(refreshes, 1);
    expect(loads, 0);
    await _pull(tester, -230);
    expect(loads, 1);
  });

  for (final header in [true, false]) {
    testWidgets(
      'reach threshold triggers before release once: header=$header',
      (tester) async {
        final pending = Completer<void>();
        var calls = 0;
        await _mount(
          tester,
          PullRefresh(
            header: const PullClassicHeader(
              triggerWhenReach: true,
              triggerDistance: 40,
            ),
            footer: const PullClassicFooter(
              triggerWhenReach: true,
              triggerDistance: 40,
            ),
            onRefresh: () {
              calls++;
              return pending.future;
            },
            onLoad: () {
              calls++;
              return pending.future;
            },
            child: const SizedBox.expand(),
          ),
        );
        final gesture = await _drag(tester, header ? 100 : -100);
        expect(calls, 1);
        await gesture.moveBy(Offset(0, header ? 30 : -30));
        await gesture.up();
        pending.complete();
        await tester.pumpAndSettle();
        expect(calls, 1);
      },
    );

    for (final mode in PullRefreshTriggerMode.values) {
      testWidgets(
        'edge-start policy across scroll-to-boundary: $mode header=$header',
        (tester) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          var calls = 0;
          await _mount(
            tester,
            PullRefresh(
              header: PullClassicHeader(triggerMode: mode),
              footer: PullClassicFooter(triggerMode: mode),
              onRefresh: () => calls++,
              onLoad: () => calls++,
              child: _list(scroll),
            ),
          );
          scroll.jumpTo(header ? 100 : scroll.position.maxScrollExtent - 100);
          await tester.pump();
          await _pull(tester, header ? 400 : -400);
          expect(calls, mode == PullRefreshTriggerMode.anywhere ? 1 : 0);
          scroll.jumpTo(header ? 0 : scroll.position.maxScrollExtent);
          await tester.pump();
          await _pull(tester, header ? 150 : -150);
          expect(calls, mode == PullRefreshTriggerMode.anywhere ? 2 : 1);
        },
      );
    }
  }

  testWidgets('onEdge accepts static content', (tester) async {
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        header: const PullClassicHeader(
          triggerMode: PullRefreshTriggerMode.onEdge,
        ),
        onRefresh: () => calls++,
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, 150);
    expect(calls, 1);
  });

  for (final axis in Axis.values) {
    for (final reverse in [true, false]) {
      testWidgets(
        'auto load follows logical end and latches boundary: $axis reverse=$reverse',
        (tester) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          var loads = 0;
          await _mount(
            tester,
            PullRefresh(
              scrollDirection: axis,
              reverse: reverse,
              autoLoadDistance: 60,
              onLoad: () => loads++,
              child: _list(scroll, axis: axis, reverse: reverse),
            ),
          );
          await tester.pumpAndSettle();
          expect(loads, 0);
          scroll.jumpTo(scroll.position.maxScrollExtent - 40);
          await tester.pumpAndSettle();
          expect(loads, 1);
          scroll.jumpTo(scroll.position.maxScrollExtent - 20);
          await tester.pumpAndSettle();
          expect(loads, 1);
          scroll.jumpTo(scroll.position.maxScrollExtent - 200);
          await tester.pumpAndSettle();
          scroll.jumpTo(scroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(loads, 2);
        },
      );
    }
  }

  testWidgets(
    'auto load noMore suppresses requests and reset permits next boundary entry',
    (tester) async {
      final scroll = ScrollController();
      final controller = PullRefreshController();
      addTearDown(scroll.dispose);
      addTearDown(controller.dispose);
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          autoLoadDistance: 60,
          onLoad: () {
            loads++;
            return PullRefreshResult.noMore;
          },
          child: _list(scroll),
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 1);
      scroll.jumpTo(scroll.position.maxScrollExtent - 200);
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 1);
      controller.resetNoMore();
      await tester.pumpAndSettle();
      expect(loads, 1);
      scroll.jumpTo(scroll.position.maxScrollExtent - 20);
      await tester.pumpAndSettle();
      expect(loads, 2);
    },
  );

  testWidgets(
    'auto load does not trigger on static content or wrong-axis scroll',
    (tester) async {
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          autoLoadDistance: 100,
          onLoad: () => loads++,
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 0);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _mount(
        tester,
        PullRefresh(
          autoLoadDistance: 100,
          onLoad: () => loads++,
          child: _list(scroll, axis: Axis.horizontal),
        ),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 0);
    },
  );

  testWidgets(
    'NestedScrollView auto load waits for both scroll-chain boundaries',
    (tester) async {
      final nested = GlobalKey<NestedScrollViewState>();
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          autoLoadDistance: 40,
          onLoad: () => loads++,
          child: NestedScrollView(
            key: nested,
            headerSliverBuilder: (_, _) => [
              const SliverAppBar(expandedHeight: 180, pinned: true),
            ],
            body: ListView.builder(
              itemExtent: 50,
              itemCount: 60,
              itemBuilder: (_, i) => Text('nested $i'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final inner = nested.currentState!.innerController;
      final outer = nested.currentState!.outerController;
      outer.jumpTo(outer.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(inner.offset, 0);
      expect(loads, 0);
      inner.jumpTo(inner.position.maxScrollExtent - 10);
      await tester.pumpAndSettle();
      expect(loads, 1);
    },
  );

  testWidgets('nested refresh containers only auto-load the nearest owner', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var outer = 0;
    var inner = 0;
    await _mount(
      tester,
      PullRefresh(
        autoLoadDistance: 40,
        onLoad: () => outer++,
        child: PullRefresh(
          autoLoadDistance: 40,
          onLoad: () => inner++,
          child: _list(scroll),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(inner, 1);
    expect(outer, 0);
  });

  testWidgets(
    'safe area adjusts edge inset and threshold without double nesting',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      await _mount(
        tester,
        MediaQuery(
          data: const MediaQueryData(
            padding: EdgeInsets.only(top: 24, bottom: 16),
          ),
          child: PullRefresh(
            controller: controller,
            onRefresh: () {},
            onLoad: () {},
            child: const SizedBox.expand(),
          ),
        ),
      );
      final layout = tester.widget<PullRefreshLayout>(
        find.byType(PullRefreshLayout),
      );
      expect(layout.leadingOverlap, 24);
      expect(layout.trailingOverlap, 16);
      expect(controller.headerState!.triggerDistance, 104);
      expect(controller.footerState!.triggerDistance, 96);
      expect(controller.headerState!.safeOffset, 24);
      expect(controller.headerState!.viewportDimension, greaterThan(0));
    },
  );

  for (final axis in Axis.values) {
    for (final reverse in [true, false]) {
      testWidgets('safe area follows physical edge: $axis reverse=$reverse', (
        tester,
      ) async {
        final controller = PullRefreshController();
        addTearDown(controller.dispose);
        await _mount(
          tester,
          MediaQuery(
            data: const MediaQueryData(
              padding: EdgeInsets.fromLTRB(10, 20, 30, 40),
            ),
            child: PullRefresh(
              controller: controller,
              scrollDirection: axis,
              reverse: reverse,
              header: const PullClassicHeader(),
              footer: const PullClassicFooter(safeArea: false),
              onRefresh: () {},
              onLoad: () {},
              child: const SizedBox.expand(),
            ),
          ),
        );
        expect(
          controller.headerState!.safeOffset,
          axis == Axis.vertical ? (reverse ? 40 : 20) : (reverse ? 30 : 10),
        );
        expect(controller.footerState!.safeOffset, 0);
      });
    }
  }

  testWidgets(
    'configurable damping and maximum visual pull preserve finger threshold',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      var refreshes = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          physics: const PullRefreshPhysics(
            dragFactor: 1,
            maxOverOffset: 30,
            spring: SpringDescription(mass: 1, stiffness: 200, damping: 30),
          ),
          header: const PullClassicHeader(
            style: PullRefreshStyle.follow,
            completeDuration: Duration.zero,
          ),
          onRefresh: () => refreshes++,
          child: const SizedBox.expand(),
        ),
      );
      final gesture = await _drag(tester, 150);
      expect(controller.headerState!.visualOffset, 30);
      expect(controller.headerState!.offset, greaterThan(80));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(controller.headerState!.visualOffset, 0);
    },
  );

  for (final position in IndicatorPosition.values) {
    testWidgets('position controls actual pixel paint order: $position', (
      tester,
    ) async {
      const boundary = ValueKey('paint order');
      await _mount(
        tester,
        RepaintBoundary(
          key: boundary,
          child: PullRefresh(
            header: TestHeader(
              position: position,
              visibility: PullRefreshVisibility.always,
              builder: (_, _) => const ColoredBox(color: Color(0xff0000ff)),
            ),
            onRefresh: () {},
            child: const SizedBox.expand(
              child: ColoredBox(color: Color(0xffff0000)),
            ),
          ),
        ),
      );
      final render = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      await tester.runAsync(() async {
        final image = await render.toImage();
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final index = (20 * image.width + image.width ~/ 2) * 4;
        expect(
          data.getUint8(index),
          position == IndicatorPosition.above ? 0 : 255,
        );
        expect(
          data.getUint8(index + 2),
          position == IndicatorPosition.above ? 255 : 0,
        );
        image.dispose();
      });
    });
  }

  testWidgets(
    'auto load starts once for a short list and avoids loops without growth',
    (tester) async {
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          autoLoadDistance: 0,
          onLoad: () => loads++,
          child: ListView(children: const [Text('short')]),
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 1);
      await tester.pumpAndSettle();
      expect(loads, 1);
    },
  );

  testWidgets(
    'auto load rearms when successful loading increases content extent',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var loads = 0;
      var count = 60;
      late StateSetter update;
      await _mount(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return PullRefresh(
              autoLoadDistance: 60,
              onLoad: () {
                loads++;
                update(() => count += 10);
                return PullRefreshResult.success;
              },
              child: ListView.builder(
                controller: scroll,
                itemExtent: 50,
                itemCount: count,
                itemBuilder: (_, i) => Text('item $i'),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(scroll.position.extentAfter, greaterThan(60));
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 2);
    },
  );

  testWidgets(
    'auto load waits for refresh and shares task/start/end lifecycle',
    (tester) async {
      final controller = PullRefreshController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      final refresh = Completer<void>();
      var loads = 0;
      var starts = 0;
      var ends = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          autoLoadDistance: 60,
          header: const TestHeader(builder: _indicatorText),
          footer: PullClassicFooter(
            onStart: (_) => starts++,
            onEnd: (_) => ends++,
          ),
          onRefresh: () => refresh.future,
          onLoad: () => loads++,
          child: _list(scroll),
        ),
      );
      await tester.pumpAndSettle();
      final task = controller.callRefresh();
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(loads, 0);
      refresh.complete();
      await tester.pumpAndSettle();
      await task;
      expect(loads, 1);
      expect(starts, 1);
      expect(ends, 1);
    },
  );

  testWidgets('auto load stays disabled without an opt-in distance', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(onLoad: () => loads++, child: _list(scroll)),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(loads, 0);
  });

  testWidgets('auto load respects hasMore even on initially short content', (
    tester,
  ) async {
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        autoLoadDistance: 60,
        hasMore: false,
        onLoad: () => loads++,
        child: ListView(children: const [Text('short')]),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 0);
  });

  testWidgets('RTL automatic loading uses the logical footer', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var loads = 0;
    await _mount(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: PullRefresh(
          scrollDirection: Axis.horizontal,
          autoLoadDistance: 60,
          onLoad: () => loads++,
          child: _list(scroll, axis: Axis.horizontal),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets('NestedScrollView body can own automatic loading', (
    tester,
  ) async {
    final nested = GlobalKey<NestedScrollViewState>();
    var loads = 0;
    await _mount(
      tester,
      NestedScrollView(
        key: nested,
        headerSliverBuilder: (_, _) => [
          const SliverAppBar(expandedHeight: 180, pinned: true),
        ],
        body: PullRefresh(
          autoLoadDistance: 40,
          onLoad: () => loads++,
          child: ListView.builder(
            itemExtent: 50,
            itemCount: 60,
            itemBuilder: (_, i) => Text('body $i'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inner = nested.currentState!.innerController;
    inner.jumpTo(inner.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets(
    'controller listeners may start a new task at retraction without old cleanup',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      final second = Completer<void>();
      var refreshes = 0;
      var startedSecond = false;
      controller.addListener(() {
        if (!startedSecond &&
            controller.headerState?.phase == PullRefreshPhase.retracting) {
          startedSecond = true;
          controller.callRefresh();
        }
      });
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: const TestHeader(
            style: PullRefreshStyle.follow,
            builder: _indicatorText,
          ),
          onRefresh: () {
            refreshes++;
            return refreshes == 1 ? Future<void>.value() : second.future;
          },
          child: const SizedBox.expand(),
        ),
      );
      final first = controller.callRefresh();
      await tester.pumpAndSettle();
      await first;
      expect(refreshes, 2);
      expect(controller.headerState!.phase, PullRefreshPhase.processing);
      expect(controller.headerState!.visualOffset, greaterThan(0));
      second.complete();
      await tester.pumpAndSettle();
      expect(controller.headerState!.phase, PullRefreshPhase.idle);
    },
  );

  testWidgets('controller survives unmount during a pending task', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final pending = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: const TestHeader(builder: _indicatorText),
        onRefresh: () => pending.future,
        child: const SizedBox.expand(),
      ),
    );
    final task = controller.callRefresh();
    await tester.pumpAndSettle();
    await _mount(tester, const SizedBox());
    pending.complete();
    await tester.pumpAndSettle();
    await task;
    expect(controller.headerState, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('physics cap also limits held content during a running task', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final pending = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        physics: const PullRefreshPhysics(maxOverOffset: 30),
        header: const TestHeader(
          style: PullRefreshStyle.follow,
          builder: _indicatorText,
        ),
        onRefresh: () => pending.future,
        child: const SizedBox.expand(),
      ),
    );
    final task = controller.callRefresh();
    await tester.pumpAndSettle();
    expect(controller.headerState!.visualOffset, 30);
    final layout = tester.widget<PullRefreshLayout>(
      find.byType(PullRefreshLayout),
    );
    expect(layout.contentOffset, 30);
    pending.complete();
    await tester.pumpAndSettle();
    await task;
  });

  testWidgets('manual load consumes the same boundary entry as auto load', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        autoLoadDistance: 60,
        footer: const TestFooter(builder: _indicatorText),
        onLoad: () {
          loads++;
          return pending.future;
        },
        child: _list(scroll),
      ),
    );
    await tester.pumpAndSettle();
    final task = controller.callLoad();
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    pending.complete();
    await tester.pumpAndSettle();
    await task;
    expect(loads, 1);
  });

  testWidgets('offstage short list does not steal active auto-load context', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        autoLoadDistance: 60,
        onLoad: () => loads++,
        child: Stack(
          children: [
            _list(scroll),
            Offstage(
              offstage: true,
              child: ListView(children: const [Text('hidden short')]),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 0);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets(
    'maximum visual distance clamps an underdamped spring at every frame',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      final pending = Completer<void>();
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          physics: const PullRefreshPhysics(
            maxOverOffset: 30,
            spring: SpringDescription(mass: 1, stiffness: 200, damping: 10),
          ),
          header: const TestHeader(
            style: PullRefreshStyle.follow,
            builder: _indicatorText,
          ),
          onRefresh: () => pending.future,
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callRefresh();
      for (var frame = 0; frame < 80; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(controller.headerState!.visualOffset, inInclusiveRange(0, 30));
      }
      pending.complete();
      await tester.pumpAndSettle();
      await task;
      expect(controller.headerState!.visualOffset, 0);
    },
  );

  testWidgets(
    'different-axis nested refresh does not block outer automatic loading',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var outer = 0;
      var inner = 0;
      await _mount(
        tester,
        PullRefresh(
          autoLoadDistance: 60,
          onLoad: () => outer++,
          child: PullRefresh(
            scrollDirection: Axis.horizontal,
            autoLoadDistance: 60,
            onLoad: () => inner++,
            child: _list(scroll),
          ),
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(outer, 1);
      expect(inner, 0);
    },
  );
}
