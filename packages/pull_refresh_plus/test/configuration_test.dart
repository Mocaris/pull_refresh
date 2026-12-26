import 'dart:async';

import 'package:flutter/material.dart' show Icons, MaterialApp, Scaffold, Card;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Future<TestGesture> _drag(WidgetTester tester, {bool header = true}) async {
  final gesture = await tester.startGesture(const Offset(400, 350));
  await gesture.moveBy(Offset(0, header ? 20 : -20));
  await tester.pump();
  await gesture.moveBy(Offset(0, header ? 140 : -140));
  await tester.pump();
  return gesture;
}

Future<void> _call(WidgetTester tester, Future<void> task) async {
  await tester.pumpAndSettle();
  await task;
}

void main() {
  testWidgets('absent header and footer resolve to Classic by default', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        onRefresh: () {},
        child: const SizedBox.expand(),
      ),
    );
    final refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(refresh.header, isNull);
    expect(refresh.footer, isNull);
    expect(refresh.physics, isNull);
    const empty = PullRefreshConfiguration(child: SizedBox());
    expect(empty.header, isA<PullClassicHeader>());
    expect(empty.footer, isA<PullClassicFooter>());
    expect(empty.physics, isA<PullRefreshPhysics>());
    final gesture = await _drag(tester);
    expect(find.byType(Card), findsNothing);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(controller.headerState!.label, '松开刷新');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('scope supplies roles, physics, labels and semantic actions', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    var refreshes = 0;
    var loads = 0;
    final semantics = tester.ensureSemantics();
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          visibility: PullRefreshVisibility.always,
          builder: (_, state) => Text('header: ${state.label}'),
        ),
        footer: TestFooter(
          style: PullRefreshStyle.unFollow,
          visibility: PullRefreshVisibility.always,
          builder: (_, state) => Text('footer: ${state.label}'),
        ),
        physics: const PullRefreshPhysics(maxOverOffset: 24),
        labelBuilder: (state) => state.isHeader ? 'Refresh' : 'Load',
        refreshSemanticLabel: 'Refresh action',
        loadSemanticLabel: 'Load action',
        child: PullRefresh(
          controller: controller,
          onRefresh: () {
            refreshes++;
          },
          onLoad: () {
            loads++;
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
    expect(find.text('header: Refresh'), findsOneWidget);
    expect(find.text('footer: Load'), findsOneWidget);
    final actions = tester
        .widget<Semantics>(
          find
              .descendant(
                of: find.byType(PullRefresh),
                matching: find.byType(Semantics),
              )
              .first,
        )
        .properties
        .customSemanticsActions!;
    expect(actions.keys.map((a) => a.label), ['Refresh action', 'Load action']);
    final gesture = await _drag(tester);
    expect(controller.headerState!.visualOffset, 24);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    await _call(tester, controller.callLoad());
    expect(loads, 1);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('explicit objects and local labels override the scope', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: const PullClassicHeader(
          visibility: PullRefreshVisibility.always,
        ),
        footer: const PullClassicFooter(
          visibility: PullRefreshVisibility.always,
        ),
        physics: const PullRefreshPhysics(maxOverOffset: 10),
        labelBuilder: (_) => 'Scope',
        child: PullRefresh(
          controller: controller,
          header: const PullClassicHeader(),
          footer: const PullClassicFooter(),
          physics: const PullRefreshPhysics(),
          labelBuilder: (_) => 'Local',
          refreshSemanticLabel: 'Local refresh',
          loadSemanticLabel: 'Local load',
          onRefresh: () {},
          onLoad: () {},
          child: const SizedBox.expand(key: ValueKey('content')),
        ),
      ),
    );
    expect(find.byType(Card), findsNothing);
    final gesture = await _drag(tester);
    expect(find.text('Local'), findsOneWidget);
    expect(controller.headerState!.visualOffset, greaterThan(10));
    await gesture.cancel();
    await tester.pumpAndSettle();
    final actions = tester
        .widget<Semantics>(
          find
              .descendant(
                of: find.byType(PullRefresh),
                matching: find.byType(Semantics),
              )
              .first,
        )
        .properties
        .customSemanticsActions!;
    expect(actions.keys.map((a) => a.label), ['Local refresh', 'Local load']);
  });

  testWidgets('nearest scope replaces defaults without leaking to siblings', (
    tester,
  ) async {
    await _mount(
      tester,
      PullRefreshConfiguration(
        labelBuilder: (_) => 'Outer',
        child: Column(
          children: [
            Expanded(
              child: PullRefresh(
                header: TestHeader(
                  visibility: PullRefreshVisibility.always,
                  builder: (_, state) => Text(state.label),
                ),
                onRefresh: () {},
                child: const SizedBox.expand(),
              ),
            ),
            Expanded(
              child: PullRefreshConfiguration(
                child: PullRefresh(
                  header: TestHeader(
                    visibility: PullRefreshVisibility.always,
                    builder: (_, state) => Text(state.label),
                  ),
                  onRefresh: () {},
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.text('Outer'), findsOneWidget);
    expect(find.text('下拉刷新'), findsOneWidget);
  });

  testWidgets(
    'idle configuration changes notify controller and preserve noMore',
    (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);
      String? oldLabel(PullRefreshIndicatorState state) => 'Old';
      String? newLabel(PullRefreshIndicatorState state) => 'New';
      final child = PullRefresh(
        controller: controller,
        onLoad: () => PullRefreshResult.noMore,
        child: const SizedBox.expand(),
      );
      await _mount(
        tester,
        PullRefreshConfiguration(labelBuilder: oldLabel, child: child),
      );
      await _call(tester, controller.callLoad());
      expect(controller.footerState!.noMore, isTrue);
      final before = notifications;
      await _mount(
        tester,
        PullRefreshConfiguration(labelBuilder: newLabel, child: child),
      );
      expect(notifications, greaterThan(before));
      expect(controller.footerState!.label, 'New');
      expect(controller.footerState!.noMore, isTrue);
      expect(controller.footerState!.result, PullRefreshResult.noMore);
      controller.resetNoMore();
      await tester.pump();
      expect(controller.footerState!.noMore, isFalse);
      expect(controller.footerState!.result, PullRefreshResult.none);
    },
  );

  testWidgets('active session keeps defaults until retraction completes', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final pending = Completer<PullRefreshResult>();
    var oldStarts = 0;
    var newStarts = 0;
    var calls = 0;
    final child = PullRefresh(
      controller: controller,
      onRefresh: () =>
          ++calls == 1 ? pending.future : PullRefreshResult.success,
      child: const SizedBox.expand(),
    );
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: PullClassicHeader(
          completeDuration: Duration.zero,
          onStart: (_) {
            oldStarts++;
          },
        ),
        labelBuilder: (_) => 'Old',
        physics: const PullRefreshPhysics(maxOverOffset: 24),
        child: child,
      ),
    );
    final gesture = await _drag(tester);
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: PullClassicHeader(
          completeDuration: Duration.zero,
          onStart: (_) {
            newStarts++;
          },
        ),
        labelBuilder: (_) => 'New',
        child: child,
      ),
    );
    expect(controller.headerState!.label, 'Old');
    await gesture.up();
    await tester.pump();
    expect(oldStarts, 1);
    expect(newStarts, 0);
    expect(controller.headerState!.label, 'Old');
    pending.complete(PullRefreshResult.success);
    await tester.pumpAndSettle();
    expect(controller.headerState!.label, 'New');
    await _call(tester, controller.callRefresh());
    expect(newStarts, 1);
  });

  for (final inBody in [false, true]) {
    testWidgets('scope works with nested static content: inBody=$inBody', (
      tester,
    ) async {
      var refreshes = 0;
      var loads = 0;
      Widget refresh(Widget child) => PullRefresh(
        onRefresh: () {
          refreshes++;
        },
        onLoad: () {
          loads++;
        },
        child: child,
      );
      final view = NestedScrollView(
        headerSliverBuilder: (_, _) => [
          const SliverToBoxAdapter(child: SizedBox(height: 160)),
        ],
        body: inBody
            ? refresh(const SizedBox.expand())
            : const SizedBox.expand(),
      );
      await _mount(
        tester,
        PullRefreshConfiguration(
          header: TestHeader(
            style: PullRefreshStyle.follow,
            builder: (_, state) => Text('Scoped ${state.label}'),
          ),
          footer: TestFooter(
            style: PullRefreshStyle.unFollow,
            builder: (_, state) => Text('Scoped ${state.label}'),
          ),
          child: inBody ? view : refresh(view),
        ),
      );
      final nested = tester.state<NestedScrollViewState>(
        find.byType(NestedScrollView),
      );
      nested.outerController.jumpTo(100);
      await tester.pumpAndSettle();
      final partial = await _drag(tester);
      await partial.up();
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      expect(nested.outerController.offset, 0);
      final header = await _drag(tester);
      expect(find.textContaining('Scoped'), findsOneWidget);
      await header.up();
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      nested.outerController.jumpTo(
        nested.outerController.position.maxScrollExtent,
      );
      await tester.pumpAndSettle();
      final footer = await _drag(tester, header: false);
      expect(find.textContaining('Scoped'), findsOneWidget);
      await footer.up();
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(tester.takeException(), isNull);
    });
  }

  test('label builder can partially override without losing state labels', () {
    String? label(PullRefreshIndicatorState state) =>
        state.phase == PullRefreshPhase.processing ? 'Working' : null;
    for (final phase in PullRefreshPhase.values) {
      for (final result in PullRefreshResult.values) {
        for (final direction in AxisDirection.values) {
          for (final header in [true, false]) {
            final state = PullRefreshIndicatorState(
              isHeader: header,
              phase: phase,
              result: result,
              axisDirection: direction,
              noMore: !header && result == PullRefreshResult.noMore,
              labelBuilder: label,
              offset: 0,
              triggerDistance: 80,
            );
            expect(
              state.label,
              phase == PullRefreshPhase.processing
                  ? 'Working'
                  : state.defaultLabel,
            );
          }
        }
      }
    }
  });
}
