import 'dart:async';

import 'package:flutter/material.dart'
    show Colors, MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/scene_indicator_view.dart';

const _start = Offset(400, 250);
const _body = ValueKey('architecture body');

class _RejectUserOffset extends ScrollPhysics {
  const _RejectUserOffset({super.parent});

  @override
  _RejectUserOffset applyTo(ScrollPhysics? ancestor) =>
      _RejectUserOffset(parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => false;
}

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Offset _delta(Axis axis, {bool header = true}) => axis == Axis.vertical
    ? Offset(0, header ? 150 : -150)
    : Offset(header ? 150 : -150, 0);

Future<void> _pull(
  WidgetTester tester, {
  Axis axis = Axis.vertical,
  bool header = true,
  Offset start = _start,
}) async {
  final gesture = await tester.startGesture(start);
  await gesture.moveBy(_delta(axis, header: header));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  for (final axis in Axis.values) {
    testWidgets('same-axis child drag owns the gesture: $axis', (tester) async {
      var refreshes = 0;
      var childDrags = 0;
      await _mount(
        tester,
        PullRefresh(
          scrollDirection: axis,
          onRefresh: () async => refreshes++,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: axis == Axis.vertical
                ? (_) => childDrags++
                : null,
            onHorizontalDragUpdate: axis == Axis.horizontal
                ? (_) => childDrags++
                : null,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await _pull(tester, axis: axis);
      expect(childDrags, greaterThan(0));
      expect(refreshes, 0);
    });

    testWidgets('orthogonal child drag does not block refresh: $axis', (
      tester,
    ) async {
      var refreshes = 0;
      await _mount(
        tester,
        PullRefresh(
          scrollDirection: axis,
          onRefresh: () async => refreshes++,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: axis == Axis.horizontal ? (_) {} : null,
            onHorizontalDragUpdate: axis == Axis.vertical ? (_) {} : null,
            onTap: () {},
            child: const SizedBox.expand(),
          ),
        ),
      );
      await _pull(tester, axis: axis);
      expect(refreshes, 1);
    });

    testWidgets('nested refresh only triggers the inner container: $axis', (
      tester,
    ) async {
      var outer = 0;
      var inner = 0;
      await _mount(
        tester,
        PullRefresh(
          scrollDirection: axis,
          onRefresh: () async => outer++,
          child: PullRefresh(
            scrollDirection: axis,
            onRefresh: () async => inner++,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await _pull(tester, axis: axis);
      expect(outer, 0);
      expect(inner, 1);
    });
  }

  testWidgets('pan gesture blocks refresh', (tester) async {
    var refreshes = 0;
    var pans = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async => refreshes++,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (_) => pans++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _pull(tester);
    expect(pans, greaterThan(0));
    expect(refreshes, 0);
  });

  testWidgets('excluded region does not disable its sibling', (tester) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async => refreshes++,
        child: const Row(
          children: [
            Expanded(child: PullRefreshIgnore(child: SizedBox.expand())),
            Expanded(child: SizedBox.expand()),
          ],
        ),
      ),
    );
    await _pull(tester, start: const Offset(200, 250));
    expect(refreshes, 0);
    await _pull(tester, start: const Offset(600, 250));
    expect(refreshes, 1);
  });

  testWidgets('exclude wrapper can also surround the refresh container', (
    tester,
  ) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefreshIgnore(
        child: PullRefresh(
          onRefresh: () async => refreshes++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _pull(tester);
    expect(refreshes, 0);
  });

  testWidgets('non-hit nested refresh does not block its outer container', (
    tester,
  ) async {
    var outer = 0;
    var inner = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async => outer++,
        child: Row(
          children: [
            Expanded(
              child: PullRefresh(
                onRefresh: () async => inner++,
                child: const SizedBox.expand(),
              ),
            ),
            const Expanded(child: SizedBox.expand()),
          ],
        ),
      ),
    );
    await _pull(tester, start: const Offset(600, 250));
    expect(outer, 1);
    expect(inner, 0);
  });

  testWidgets('different-axis nested containers keep independent gestures', (
    tester,
  ) async {
    var vertical = 0;
    var horizontal = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async => vertical++,
        child: PullRefresh(
          scrollDirection: Axis.horizontal,
          onRefresh: () async => horizontal++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _pull(tester);
    await _pull(tester, axis: Axis.horizontal);
    expect(vertical, 1);
    expect(horizontal, 1);
  });

  for (final header in [true, false]) {
    testWidgets('physics rejecting input does not block pulling: $header', (
      tester,
    ) async {
      final controller = ScrollController(initialScrollOffset: 100);
      addTearDown(controller.dispose);
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async => calls++,
          onLoad: () async => calls++,
          child: ListView.builder(
            controller: controller,
            physics: const _RejectUserOffset(),
            itemCount: 100,
            itemExtent: 50,
            itemBuilder: (_, index) => Text('$index'),
          ),
        ),
      );
      await _pull(tester, header: header);
      expect(controller.offset, 100);
      expect(calls, 1);
    });

    testWidgets(
      'configuration stays fixed until retraction completes: $header',
      (tester) async {
        final task = Completer<void>();
        final end = Completer<void>();
        late StateSetter update;
        var replacement = false;
        double? oldEndExtent;
        final tasks = <String>[];
        PullRefreshIndicatorState? displayed;
        await _mount(
          tester,
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              final name = replacement ? 'new' : 'old';
              final indicator = TestHeader(
                extent: replacement ? 180 : 72,
                style: replacement
                    ? PullRefreshStyle.fixed
                    : PullRefreshStyle.follow,
                completeDuration: const Duration(milliseconds: 100),
                onEnd: replacement
                    ? null
                    : (state) {
                        oldEndExtent = state.offset;
                        expect(state.phase, PullRefreshPhase.ending);
                        return end.future;
                      },
                builder: (_, state) {
                  displayed = state;
                  return Text(name);
                },
              );
              Future<void> run() async {
                tasks.add(name);
                if (!replacement) await task.future;
              }

              return PullRefresh(
                onRefresh: header ? run : null,
                onLoad: header ? null : run,
                header: indicator,
                footer: indicator,
                child: const SizedBox.expand(key: _body),
              );
            },
          ),
        );
        final original = tester.getRect(find.byKey(_body));
        await _pull(tester, header: header);
        expect(displayed!.visualOffset, 72);
        update(() => replacement = true);
        await tester.pump();
        expect(find.text('old'), findsOneWidget);
        expect(find.text('new'), findsNothing);
        expect(displayed!.offset, 72);
        expect(displayed!.visualOffset, 72);
        task.complete();
        await tester.pump();
        await tester.pump();
        expect(displayed!.phase, PullRefreshPhase.result);
        await tester.pump(const Duration(milliseconds: 100));
        expect(oldEndExtent, 72);
        end.complete();
        await tester.pump();
        await tester.pump();
        expect(displayed!.phase, PullRefreshPhase.retracting);
        expect(find.text('old'), findsOneWidget);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(_body)), original);
        final next = await tester.startGesture(_start);
        await next.moveBy(_delta(Axis.vertical, header: header));
        await tester.pump();
        expect(find.text('new'), findsOneWidget);
        expect(tester.getRect(find.byKey(_body)), original);
        await next.up();
        await tester.pumpAndSettle();
        expect(tasks, ['old', 'new']);
      },
    );
  }

  testWidgets('direction and threshold changes apply to the next gesture', (
    tester,
  ) async {
    var replacement = false;
    late StateSetter update;
    var calls = 0;
    PullRefreshIndicatorState? displayed;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return PullRefresh(
            scrollDirection: replacement ? Axis.horizontal : Axis.vertical,
            triggerDistance: replacement ? 240 : 80,
            onRefresh: () async => calls++,
            header: TestHeader(
              builder: (_, state) {
                displayed = state;
                return const SizedBox();
              },
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    final first = await tester.startGesture(_start);
    await first.moveBy(const Offset(0, 60));
    await tester.pump();
    update(() => replacement = true);
    await tester.pump();
    await first.moveBy(const Offset(0, 90));
    await tester.pump();
    expect(displayed!.axis, Axis.vertical);
    expect(displayed!.triggerDistance, 80);
    await first.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
    await _pull(tester, axis: Axis.horizontal);
    expect(calls, 1);
    expect(displayed!.axis, Axis.horizontal);
    expect(displayed!.triggerDistance, 240);
  });

  testWidgets('late-mounted scene uses the current core ending phase', (
    tester,
  ) async {
    final task = Completer<void>();
    final end = Completer<void>();
    late StateSetter update;
    var showScene = false;
    PullRefreshPhase? scenePhase;
    PullRefreshPhase? corePhase;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return PullRefresh(
            onRefresh: () => task.future,
            header: TestHeader(
              completeDuration: const Duration(milliseconds: 100),
              onEnd: (state) {
                expect(state.phase, PullRefreshPhase.ending);
                expect(scenePhase, PullRefreshPhase.ending);
                return end.future;
              },
              builder: (_, state) {
                corePhase = state.phase;
                if (!showScene) return const SizedBox();
                return SceneIndicatorView(
                  state: state,
                  builder: (_, mode, reduced) {
                    scenePhase = mode;
                    return const SizedBox();
                  },
                );
              },
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    await _pull(tester);
    task.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    update(() => showScene = true);
    await tester.pump();
    expect(scenePhase, PullRefreshPhase.result);
    update(() => showScene = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 59));
    expect(corePhase, PullRefreshPhase.result);
    update(() => showScene = true);
    await tester.pump(const Duration(milliseconds: 1));
    expect(corePhase, PullRefreshPhase.ending);
    expect(scenePhase, PullRefreshPhase.ending);
    end.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('nested body owns refresh and tracks changing header overlap', (
    tester,
  ) async {
    final task = Completer<void>();
    const innerKey = ValueKey('nested inner refresh');
    const marker = ValueKey('nested indicator');
    late StateSetter update;
    late SliverOverlapAbsorberHandle overlap;
    var toolbarHeight = 56.0;
    var outer = 0;
    var inner = 0;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return PullRefresh(
            onRefresh: () async => outer++,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) {
                overlap = NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                );
                return [
                  SliverOverlapAbsorber(
                    handle: overlap,
                    sliver: SliverAppBar(
                      pinned: true,
                      expandedHeight: 180,
                      toolbarHeight: toolbarHeight,
                      title: const Text('nested header'),
                    ),
                  ),
                ];
              },
              body: PullRefresh(
                key: innerKey,
                onRefresh: () async {
                  inner++;
                  await task.future;
                },
                header: TestHeader(
                  builder: (_, state) =>
                      const ColoredBox(key: marker, color: Colors.blue),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          );
        },
      ),
    );
    await _pull(tester);
    expect(outer, 0);
    expect(inner, 1);
    double indicatorInset() =>
        tester.getRect(find.byKey(marker)).top -
        tester.getRect(find.byKey(innerKey)).top;
    expect(indicatorInset(), closeTo(overlap.layoutExtent!, .001));
    final before = indicatorInset();
    update(() => toolbarHeight = 96);
    await tester.pumpAndSettle();
    expect(indicatorInset(), closeTo(overlap.layoutExtent!, .001));
    expect(indicatorInset(), closeTo(before + 40, .001));
    task.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('semantic restart during retraction uses the new configuration', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final oldTask = Completer<void>();
    final newTask = Completer<void>();
    late StateSetter update;
    var replacement = false;
    final calls = <String>[];
    PullRefreshIndicatorState? displayed;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          final name = replacement ? 'new' : 'old';
          return PullRefresh(
            onRefresh: () {
              calls.add(name);
              return replacement ? newTask.future : oldTask.future;
            },
            header: TestHeader(
              extent: replacement ? 180 : 72,
              style: PullRefreshStyle.follow,
              builder: (_, state) {
                displayed = state;
                return Text(name);
              },
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    await _pull(tester);
    update(() => replacement = true);
    await tester.pump();
    oldTask.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(displayed!.phase, PullRefreshPhase.retracting);
    tester.semantics.customAction(
      find.semantics.byAction(SemanticsAction.customAction),
      const CustomSemanticsAction(label: '刷新'),
    );
    await tester.pumpAndSettle();
    expect(calls, ['old', 'new']);
    expect(find.text('new'), findsOneWidget);
    expect(displayed!.visualOffset, 180);
    expect(displayed!.phase, PullRefreshPhase.processing);
    newTask.complete();
    await tester.pumpAndSettle();
    semantics.dispose();
  });
}
