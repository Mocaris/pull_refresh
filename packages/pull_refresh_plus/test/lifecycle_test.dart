import 'dart:async';

import 'package:flutter/material.dart' show Colors, MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

const _bodyKey = ValueKey('lifecycle body');

Future<void> _mount(WidgetTester tester, Widget widget) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

Future<void> _pull(
  WidgetTester tester,
  bool isHeader, {
  double distance = 150,
  bool cancel = false,
}) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(Offset(0, isHeader ? distance : -distance));
  await tester.pump();
  if (cancel) {
    await gesture.cancel();
  } else {
    await gesture.up();
  }
  await tester.pump();
}

class _StrategyIndicator extends PullRefreshIndicator {
  const _StrategyIndicator(this.events) : super(style: PullRefreshStyle.follow);
  final List<String> events;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      Text('strategy: ${state.label}');

  @override
  void onStart(PullRefreshIndicatorState state) =>
      events.add('start:${state.phase.name}');

  @override
  void onEnd(PullRefreshIndicatorState state) =>
      events.add('end:${state.phase.name}');
}

void main() {
  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      testWidgets('hooks wait under shared lock: header=$isHeader $style', (
        tester,
      ) async {
        final start = Completer<void>();
        final task = Completer<void>();
        final end = Completer<void>();
        final events = <String>[];
        PullRefreshIndicatorState? state;
        final indicator = TestHeader(
          style: style,
          completeDuration: const Duration(milliseconds: 100),
          onStart: (value) {
            expect(value.isHeader, isHeader);
            expect(value.phase, PullRefreshPhase.ready);
            expect(value.result, PullRefreshResult.none);
            expect(value.phase, PullRefreshPhase.ready);
            events.add('start');
            return start.future;
          },
          onEnd: (value) {
            expect(value.isHeader, isHeader);
            expect(value.result, PullRefreshResult.success);
            expect(value.result, PullRefreshResult.success);
            expect(value.phase, PullRefreshPhase.ending);
            events.add('end');
            return end.future;
          },
          builder: (_, value) {
            state = value;
            return Text(value.label);
          },
        );
        Future<void> run() {
          events.add('task');
          return task.future;
        }

        await _mount(
          tester,
          PullRefresh(
            onRefresh: run,
            onLoad: run,
            header: indicator,
            footer: indicator,
            child: const SizedBox.expand(
              child: ColoredBox(key: _bodyKey, color: Colors.white),
            ),
          ),
        );
        final original = tester.getRect(find.byKey(_bodyKey));
        await _pull(tester, isHeader);
        await tester.pumpAndSettle();
        expect(events, ['start']);
        expect(state!.phase, PullRefreshPhase.ready);
        await _pull(tester, !isHeader);
        expect(events, ['start']);
        start.complete();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(events, ['start', 'task']);
        expect(state!.phase, PullRefreshPhase.processing);
        expect(state!.result, PullRefreshResult.none);
        expect(state!.phase, PullRefreshPhase.processing);
        final held = tester.getRect(find.byKey(_bodyKey));
        task.complete();
        await tester.pump();
        await tester.pump();
        expect(state!.result, PullRefreshResult.success);
        expect(state!.phase, PullRefreshPhase.result);
        await tester.pump(const Duration(milliseconds: 99));
        expect(events, ['start', 'task']);
        await tester.pump(const Duration(milliseconds: 1));
        expect(events, ['start', 'task', 'end']);
        await _pull(tester, !isHeader);
        expect(events, ['start', 'task', 'end']);
        expect(tester.getRect(find.byKey(_bodyKey)), held);
        end.complete();
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(_bodyKey)), original);
        expect(find.text(isHeader ? '刷新成功' : '加载成功'), findsNothing);
      });
    }

    testWidgets('cancelled pulls skip hooks: header=$isHeader', (tester) async {
      final events = <String>[];
      final indicator = PullClassicHeader(
        onStart: (_) => events.add('start'),
        onEnd: (_) => events.add('end'),
      );
      await _mount(
        tester,
        PullRefresh(
          header: indicator,
          footer: indicator,
          onRefresh: () async => events.add('task'),
          onLoad: () async => events.add('task'),
          child: const SizedBox.expand(),
        ),
      );
      await _pull(tester, isHeader, distance: 50);
      await tester.pumpAndSettle();
      await _pull(tester, isHeader, cancel: true);
      await tester.pumpAndSettle();
      expect(events, isEmpty);
    });

    for (final phase in ['start', 'task', 'end']) {
      for (final asynchronous in [false, true]) {
        testWidgets(
          'errors release lifecycle lock: header=$isHeader phase=$phase async=$asynchronous',
          (tester) async {
            final error = StateError(phase);
            var fail = true;
            var tasks = 0;
            var ends = 0;
            FutureOr<void> invoke(String current) {
              if (fail && phase == current) {
                if (asynchronous) return Future<void>.error(error);
                throw error;
              }
            }

            final indicator = PullClassicHeader(
              completeDuration: Duration.zero,
              onStart: (_) => invoke('start'),
              onEnd: (value) {
                ends++;
                if (fail && phase != 'end') {
                  expect(value.result, PullRefreshResult.failure);
                  expect(value.phase, PullRefreshPhase.ending);
                }
                return invoke('end');
              },
            );
            Future<void> run() {
              tasks++;
              final result = invoke('task');
              return result is Future<void> ? result : Future<void>.value();
            }

            await _mount(
              tester,
              PullRefresh(
                header: indicator,
                footer: indicator,
                onRefresh: isHeader ? run : null,
                onLoad: isHeader ? null : run,
                child: const SizedBox.expand(),
              ),
            );
            await _pull(tester, isHeader);
            expect(tester.takeException(), same(error));
            await tester.pumpAndSettle();
            expect(ends, 1);
            expect(tasks, phase == 'start' ? 0 : 1);
            fail = false;
            await _pull(tester, isHeader);
            await tester.pumpAndSettle();
            expect(ends, 2);
            expect(tasks, phase == 'start' ? 1 : 2);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final phase in ['start', 'task', 'end']) {
    testWidgets('disposing during $phase stops lifecycle', (tester) async {
      final pending = Completer<void>();
      final events = <String>[];
      FutureOr<void> invoke(String current) {
        events.add(current);
        if (phase == current) return pending.future;
      }

      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async => await invoke('task'),
          header: PullClassicHeader(
            completeDuration: Duration.zero,
            onStart: (_) => invoke('start'),
            onEnd: (_) => invoke('end'),
          ),
          child: const SizedBox.expand(),
        ),
      );
      await _pull(tester, true);
      final before = List<String>.of(events);
      expect(before.last, phase);
      await tester.pumpWidget(const SizedBox());
      pending.completeError(StateError('disposed'));
      await tester.pump();
      await tester.pump();
      expect(events, before);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('subclass controls appearance and lifecycle', (tester) async {
    final events = <String>[];
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async => events.add('task'),
        header: _StrategyIndicator(events),
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump();
    expect(find.text('strategy: 松开刷新'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(events, ['start:ready', 'task', 'end:ending']);
  });

  testWidgets('end hook receives footer noMore result', (tester) async {
    var hasMore = true;
    late StateSetter update;
    bool? noMore;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return PullRefresh(
            hasMore: hasMore,
            onLoad: () async => update(() => hasMore = false),
            footer: PullClassicFooter(onEnd: (state) => noMore = state.noMore),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    await _pull(tester, false);
    await tester.pumpAndSettle();
    expect(noMore, isTrue);
  });

  testWidgets('running lifecycle retains its indicator configuration', (
    tester,
  ) async {
    final task = Completer<void>();
    var replace = false;
    late StateSetter update;
    final ends = <String>[];
    await _mount(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          final name = replace ? 'new' : 'old';
          return PullRefresh(
            onRefresh: () => task.future,
            header: TestHeader(
              onEnd: (_) => ends.add(name),
              builder: (_, state) => Text(state.label),
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    await _pull(tester, true);
    await tester.pumpAndSettle();
    update(() => replace = true);
    await tester.pump();
    task.complete();
    await tester.pumpAndSettle();
    expect(ends, ['old']);
  });

  testWidgets('disposing during result dwell skips end hook', (tester) async {
    var ends = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {},
        header: PullClassicHeader(
          completeDuration: const Duration(milliseconds: 100),
          onEnd: (_) => ends++,
        ),
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, true);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 110));
    expect(ends, 0);
    expect(tester.takeException(), isNull);
  });
}
