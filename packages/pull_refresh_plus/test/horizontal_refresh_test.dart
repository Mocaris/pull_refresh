import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors, MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

const _body = ValueKey('horizontal body');
const _header = ValueKey('horizontal header');
const _footer = ValueKey('horizontal footer');

Future<void> _mount(WidgetTester tester, Widget child, {bool rtl = false}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(body: child),
        ),
      ),
    );
Future<TestGesture> _drag(WidgetTester tester, Offset delta) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(delta);
  await tester.pump();
  return gesture;
}

Future<void> _pull(WidgetTester tester, double dx) async {
  final gesture = await _drag(tester, Offset(dx, 0));
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _scroll(
  String kind,
  ScrollController controller,
  bool reverse, {
  ScrollPhysics physics = const ClampingScrollPhysics(),
}) {
  Widget item(BuildContext context, int index) =>
      Center(child: Text('item $index'));
  return switch (kind) {
    'grid' => GridView.builder(
      controller: controller,
      scrollDirection: Axis.horizontal,
      reverse: reverse,
      physics: physics,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 100,
      ),
      itemCount: 80,
      itemBuilder: item,
    ),
    'single' => SingleChildScrollView(
      controller: controller,
      scrollDirection: Axis.horizontal,
      reverse: reverse,
      physics: physics,
      child: Row(
        children: [
          for (var i = 0; i < 80; i++)
            SizedBox(width: 100, child: Center(child: Text('item $i'))),
        ],
      ),
    ),
    _ => ListView.builder(
      controller: controller,
      scrollDirection: Axis.horizontal,
      reverse: reverse,
      physics: physics,
      itemExtent: 100,
      itemCount: 80,
      itemBuilder: item,
    ),
  };
}

void main() {
  for (final rtl in [false, true]) {
    for (final reverse in [false, true]) {
      final sign = rtl == reverse ? 1.0 : -1.0;
      for (final header in [true, false]) {
        for (final layer in [
          IndicatorPosition.above,
          IndicatorPosition.behind,
        ]) {
          for (final style in PullRefreshStyle.values) {
            testWidgets(
              'horizontal static layout and completion: rtl=$rtl reverse=$reverse header=$header $style $layer',
              (tester) async {
                final task = Completer<void>();
                PullRefreshIndicatorState? state;
                var starts = 0;
                var ends = 0;
                final indicator = TestHeader(
                  extent: 64,
                  style: style,
                  position: layer,
                  onStart: (_) => starts++,
                  onEnd: (_) => ends++,
                  builder: (context, value) {
                    state = value;
                    return ColoredBox(
                      key: header ? _header : _footer,
                      color: Colors.blue,
                    );
                  },
                );
                await _mount(
                  tester,
                  PullRefresh(
                    scrollDirection: Axis.horizontal,
                    reverse: reverse,
                    header: header ? indicator : const PullClassicHeader(),
                    footer: header ? const PullClassicFooter() : indicator,
                    onRefresh: header ? () => task.future : null,
                    onLoad: header ? null : () => task.future,
                    child: const ColoredBox(
                      key: _body,
                      color: Colors.white,
                      child: SizedBox.expand(),
                    ),
                  ),
                  rtl: rtl,
                );
                final original = tester.getRect(find.byKey(_body));
                final dx = sign * (header ? 140 : -140);
                final gesture = await _drag(tester, Offset(dx, 0));
                expect(state!.axis, Axis.horizontal);
                expect(
                  state!.axisDirection,
                  sign > 0 ? AxisDirection.right : AxisDirection.left,
                );
                expect(state!.phase, PullRefreshPhase.armed);
                final pulledBody = tester.getRect(find.byKey(_body));
                final pulledIndicator = tester.getRect(
                  find.byKey(header ? _header : _footer),
                );
                expect(pulledBody.top, original.top);
                expect(pulledIndicator.width, 64);
                final offset = state!.visualOffset;
                expect(
                  pulledBody.left - original.left,
                  closeTo(
                    style == PullRefreshStyle.fixed ? 0 : dx.sign * offset,
                    .001,
                  ),
                );
                final position = switch (style) {
                  PullRefreshStyle.fixed => 0.0,
                  PullRefreshStyle.follow => offset - 64,
                  PullRefreshStyle.unFollow => math.min(0.0, offset - 64),
                };
                expect(
                  dx > 0
                      ? pulledIndicator.left - original.left
                      : original.right - pulledIndicator.right,
                  closeTo(
                    layer == IndicatorPosition.behind
                        ? math.max(0.0, position)
                        : position,
                    .001,
                  ),
                );
                await gesture.up();
                await tester.pump();
                expect(tester.getRect(find.byKey(_body)), pulledBody);
                expect(
                  tester.getRect(find.byKey(header ? _header : _footer)),
                  pulledIndicator,
                );
                await tester.pump(const Duration(milliseconds: 600));
                expect(starts, 1);
                expect(state!.phase, PullRefreshPhase.processing);
                expect(
                  (tester.getRect(find.byKey(_body)).left - original.left)
                      .abs(),
                  closeTo(style == PullRefreshStyle.fixed ? 0 : 64, .001),
                );
                task.complete();
                await tester.pumpAndSettle();
                expect(ends, 1);
                expect(tester.getRect(find.byKey(_body)), original);
                expect(find.byKey(header ? _header : _footer), findsNothing);
                expect(tester.takeException(), isNull);
              },
            );
          }
        }
      }
      for (final kind in ['list', 'grid', 'single']) {
        testWidgets(
          'horizontal $kind reaches native boundaries: rtl=$rtl reverse=$reverse',
          (tester) async {
            final controller = ScrollController();
            addTearDown(controller.dispose);
            var refreshes = 0;
            var loads = 0;
            await _mount(
              tester,
              PullRefresh(
                scrollDirection: Axis.horizontal,
                reverse: reverse,
                onRefresh: () async => refreshes++,
                onLoad: () async => loads++,
                child: _scroll(kind, controller, reverse),
              ),
              rtl: rtl,
            );
            controller.jumpTo(200);
            await tester.pump();
            await _pull(tester, sign * 90);
            expect(controller.offset, lessThan(200));
            expect(refreshes, 0);
            expect(loads, 0);
            controller.jumpTo(controller.position.minScrollExtent);
            await tester.pump();
            await _pull(tester, sign * 140);
            expect(refreshes, 1);
            controller.jumpTo(controller.position.maxScrollExtent);
            await tester.pump();
            await _pull(tester, -sign * 140);
            expect(loads, 1);
            expect(tester.takeException(), isNull);
          },
        );
      }
      for (final inside in [false, true]) {
        testWidgets(
          'horizontal nested scroll chain gates both boundaries: inside=$inside rtl=$rtl reverse=$reverse',
          (tester) async {
            final nestedKey = GlobalKey<NestedScrollViewState>();
            var refreshes = 0;
            var loads = 0;
            Widget refresh(Widget child) => PullRefresh(
              scrollDirection: Axis.horizontal,
              reverse: reverse,
              onRefresh: () async => refreshes++,
              onLoad: () async => loads++,
              child: child,
            );
            final list = ListView.builder(
              scrollDirection: Axis.horizontal,
              reverse: reverse,
              primary: true,
              physics: const ClampingScrollPhysics(),
              itemExtent: 100,
              itemCount: 80,
              itemBuilder: (_, i) => Text('item $i'),
            );
            final nested = NestedScrollView(
              key: nestedKey,
              scrollDirection: Axis.horizontal,
              reverse: reverse,
              physics: const ClampingScrollPhysics(),
              headerSliverBuilder: (_, _) => [
                const SliverToBoxAdapter(
                  child: SizedBox(
                    width: 100,
                    child: ColoredBox(color: Colors.amber),
                  ),
                ),
              ],
              body: inside ? refresh(list) : list,
            );
            await _mount(tester, inside ? nested : refresh(nested), rtl: rtl);
            final outer = nestedKey.currentState!.outerController;
            final inner = nestedKey.currentState!.innerController;
            outer.jumpTo(50);
            inner.jumpTo(200);
            await tester.pump();
            await _pull(tester, sign * 90);
            expect(refreshes, 0);
            outer.jumpTo(outer.position.minScrollExtent);
            await tester.pump();
            await _pull(tester, sign * 140);
            expect(refreshes, 1);
            outer.jumpTo(outer.position.maxScrollExtent);
            inner.jumpTo(inner.position.maxScrollExtent);
            await tester.pump();
            await _pull(tester, -sign * 140);
            expect(loads, 1);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets(
    'horizontal ignores vertical, small, cancelled pulls and no-more loading',
    (tester) async {
      var refreshes = 0;
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          scrollDirection: Axis.horizontal,
          hasMore: false,
          onRefresh: () async => refreshes++,
          onLoad: () async => loads++,
          child: const SizedBox.expand(),
        ),
      );
      for (final delta in [
        const Offset(0, 140),
        const Offset(40, 0),
        const Offset(-140, 0),
      ]) {
        final gesture = await _drag(tester, delta);
        await gesture.up();
        await tester.pumpAndSettle();
      }
      final cancelled = await _drag(tester, const Offset(140, 0));
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      expect(loads, 0);
      await _pull(tester, 140);
      expect(refreshes, 1);
    },
  );

  testWidgets('horizontal native bounce is compensated once', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        scrollDirection: Axis.horizontal,
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: (_, _) => const ColoredBox(key: _header, color: Colors.blue),
        ),
        onRefresh: () async {},
        child: _scroll(
          'list',
          controller,
          false,
          physics: const BouncingScrollPhysics(),
        ),
      ),
    );
    final original = tester.getRect(find.text('item 0'));
    final gesture = await _drag(tester, const Offset(140, 0));
    expect(controller.offset, lessThan(0));
    final item = tester.getRect(find.text('item 0'));
    final indicator = tester.getRect(find.byKey(_header));
    expect(item.left - original.left, closeTo(indicator.right, .001));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(tester.getRect(find.text('item 0')), original);
  });
}
