import 'dart:async';

import 'package:flutter/material.dart' show Colors, MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';
import 'package:pull_refresh_plus/src/indicator/indicator_layout.dart';
import 'package:pull_refresh_plus/src/indicator/styles/indicator_styles.dart';

const _marker = ValueKey('revealed indicator');

Rect _paintedRect(WidgetTester tester) {
  final finder = find.byKey(_marker);
  var rect = tester.getRect(finder);
  for (final element
      in find
          .ancestor(of: finder, matching: find.byType(ClipRect))
          .evaluate()) {
    final widget = element.widget as ClipRect;
    final box = element.renderObject! as RenderBox;
    final clip = widget.clipper?.getClip(box.size) ?? Offset.zero & box.size;
    rect = rect.intersect(clip.shift(box.localToGlobal(Offset.zero)));
  }
  return rect;
}

Widget _indicator(BuildContext context, PullRefreshIndicatorState state) =>
    const ColoredBox(key: _marker, color: Colors.blue);

void main() {
  for (final axis in Axis.values) {
    testWidgets(
      'layer and motion changes retain both indicators and content: $axis',
      (tester) async {
        final controller = PullRefreshController();
        addTearDown(controller.dispose);
        const headerKey = ValueKey('header state');
        const footerKey = ValueKey('footer state');
        const bodyKey = ValueKey('body state');
        late StateSetter update;
        var style = PullRefreshStyle.fixed;
        var rearHeader = true;
        Widget appearance(
          BuildContext context,
          PullRefreshIndicatorState state,
        ) => StatefulBuilder(
          key: state.isHeader ? headerKey : footerKey,
          builder: (_, _) => Text(state.label),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return PullRefresh(
                    controller: controller,
                    scrollDirection: axis,
                    header: TestHeader(
                      style: style,
                      visibility: PullRefreshVisibility.always,
                      position: rearHeader
                          ? IndicatorPosition.behind
                          : IndicatorPosition.above,
                      builder: appearance,
                    ),
                    footer: TestFooter(
                      style: style,
                      visibility: PullRefreshVisibility.always,
                      position: rearHeader
                          ? IndicatorPosition.above
                          : IndicatorPosition.behind,
                      builder: appearance,
                    ),
                    onRefresh: () => PullRefreshResult.none,
                    onLoad: () => PullRefreshResult.none,
                    child: StatefulBuilder(
                      key: bodyKey,
                      builder: (_, _) => const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        final states = {
          for (final key in [headerKey, footerKey, bodyKey])
            key: tester.state(find.byKey(key)),
        };
        for (final next in PullRefreshStyle.values) {
          update(() {
            style = next;
            rearHeader = !rearHeader;
          });
          await tester.pumpAndSettle();
          for (final header in [true, false]) {
            final task = header
                ? controller.callRefresh()
                : controller.callLoad();
            await tester.pumpAndSettle();
            await task;
            for (final entry in states.entries) {
              expect(tester.state(find.byKey(entry.key)), same(entry.value));
            }
          }
        }
      },
    );
  }

  for (final header in [true, false]) {
    testWidgets(
      'behind clips unrevealed area over transparent content: header=$header',
      (tester) async {
        const indicator = TestHeader(
          extent: 64,
          style: PullRefreshStyle.follow,
          position: IndicatorPosition.behind,
          builder: _indicator,
        );
        final layout = indicatorStyleLayout(PullRefreshStyle.follow);
        for (final offset in [0.0, 16.0, 63.0, 64.0, 96.0, 32.0, 0.0]) {
          IndicatorPresentation presentation(bool top) => (
            indicator: indicator,
            state: PullRefreshIndicatorState(
              isHeader: top,
              phase: PullRefreshPhase.drag,
              offset: offset,
              triggerDistance: 80,
            ),
            layout: layout,
            geometry: layout.geometry(offset, 64),
            behindContent: true,
            visible: top == header,
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: PullRefreshLayout(
                  header: presentation(true),
                  footer: presentation(false),
                  pullDown: header,
                  contentOffset: offset,
                  nativeOverscroll: 0,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          );
          expect(
            _paintedRect(tester).height,
            closeTo(offset.clamp(0, 64), .001),
          );
          expect(tester.getRect(find.byKey(_marker)).height, 64);
        }
      },
    );

    testWidgets(
      'behind remains clipped when switching to fixed: header=$header',
      (tester) async {
        final task = Completer<void>();
        final indicator = TestHeader(
          style: PullRefreshStyle.follow,
          position: IndicatorPosition.behind,
          processingStyle: PullRefreshStyle.fixed,
          builder: _indicator,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PullRefresh(
                header: indicator,
                footer: indicator,
                onRefresh: header ? () => task.future : null,
                onLoad: header ? null : () => task.future,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(Offset(0, header ? 110 : -110));
        await tester.pump();
        final pulled = _paintedRect(tester);
        expect(pulled.height, lessThan(56));
        await gesture.up();
        await tester.pump();
        expect(_paintedRect(tester), pulled);
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          (_paintedRect(tester).height - pulled.height).abs(),
          lessThan(5),
        );
        await tester.pumpAndSettle();
        expect(_paintedRect(tester).height, 0);
        task.complete();
        await tester.pumpAndSettle();
        expect(find.byKey(_marker), findsNothing);
      },
    );
  }
}
