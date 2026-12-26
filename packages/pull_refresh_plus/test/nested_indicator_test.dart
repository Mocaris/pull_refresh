import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/styles/indicator_viewport.dart';

const _indicators = [
  (
    'Classic',
    PullClassicHeader(),
    PullClassicFooter(),
    PullRefreshStyle.follow,
  ),
  (
    'Material',
    PullMaterialHeader(),
    PullMaterialFooter(),
    PullRefreshStyle.fixed,
  ),
  (
    'Cupertino',
    PullCupertinoHeader(),
    PullCupertinoFooter(),
    PullRefreshStyle.follow,
  ),
  ('Bezier', PullBezierHeader(), PullBezierFooter(), PullRefreshStyle.follow),
  (
    'BezierCircle',
    PullBezierCircleHeader(),
    PullBezierCircleFooter(),
    PullRefreshStyle.follow,
  ),
  (
    'WaterDrop',
    PullWaterDropHeader(),
    PullWaterDropFooter(),
    PullRefreshStyle.unFollow,
  ),
  (
    'WaterDropMaterial',
    PullWaterDropMaterialHeader(),
    PullWaterDropMaterialFooter(),
    PullRefreshStyle.fixed,
  ),
  (
    'Phoenix',
    PullPhoenixHeader(),
    PullPhoenixFooter(),
    PullRefreshStyle.follow,
  ),
  ('Taurus', PullTaurusHeader(), PullTaurusFooter(), PullRefreshStyle.follow),
  (
    'Delivery',
    PullDeliveryHeader(),
    PullDeliveryFooter(),
    PullRefreshStyle.follow,
  ),
];

const _inner = ValueKey('inner refresh');
const _body = ValueKey('nested body');
const _headerBottom = ValueKey('pinned bottom');

Rect _visibleIndicator(WidgetTester tester) {
  final viewport = find.descendant(
    of: find.byKey(_inner),
    matching: find.byType(IndicatorViewport),
  );
  final box = find
      .descendant(of: viewport, matching: find.byType(Positioned))
      .first;
  var rect = tester.getRect(box);
  for (final element
      in find.ancestor(of: box, matching: find.byType(ClipRect)).evaluate()) {
    final widget = element.widget as ClipRect;
    final render = element.renderObject! as RenderBox;
    final clip =
        widget.clipper?.getClip(render.size) ?? Offset.zero & render.size;
    rect = rect.intersect(clip.shift(render.localToGlobal(Offset.zero)));
  }
  return rect;
}

void main() {
  for (final (name, headerIndicator, footerIndicator, style) in _indicators) {
    test('$name uses the motion required by its appearance for both edges', () {
      expect(headerIndicator.style, style);
      expect(footerIndicator.style, style);
      expect(headerIndicator.processingStyle, isNull);
      expect(footerIndicator.processingStyle, isNull);
    });

    for (final header in [true, false]) {
      for (final staticBody in [true, false]) {
        testWidgets(
          '$name nested lifecycle clears overlap and restarts: header=$header static=$staticBody',
          (tester) async {
            final controller = PullRefreshController();
            addTearDown(controller.dispose);
            final nested = GlobalKey<NestedScrollViewState>();
            final pending = Completer<PullRefreshResult>();
            final phases = <PullRefreshPhase>[];
            var outerCalls = 0;
            var refreshes = 0;
            var loads = 0;
            PullRefreshIndicatorState state() =>
                header ? controller.headerState! : controller.footerState!;
            controller.addListener(() => phases.add(state().phase));
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: PullRefresh(
                    onRefresh: () => outerCalls++,
                    onLoad: () => outerCalls++,
                    child: NestedScrollView(
                      key: nested,
                      physics: const ClampingScrollPhysics(),
                      floatHeaderSlivers: true,
                      headerSliverBuilder: (context, _) => [
                        SliverOverlapAbsorber(
                          handle:
                              NestedScrollView.sliverOverlapAbsorberHandleFor(
                                context,
                              ),
                          sliver: const SliverAppBar(
                            expandedHeight: 200,
                            pinned: true,
                            floating: true,
                            title: Text('pinned header'),
                            bottom: PreferredSize(
                              preferredSize: Size.fromHeight(40),
                              child: SizedBox(height: 40, key: _headerBottom),
                            ),
                          ),
                        ),
                      ],
                      body: Builder(
                        builder: (context) => PullRefresh(
                          key: _inner,
                          controller: controller,
                          header: headerIndicator,
                          footer: footerIndicator,
                          onRefresh: () {
                            refreshes++;
                            return pending.future;
                          },
                          onLoad: () {
                            loads++;
                            return pending.future;
                          },
                          child: ColoredBox(
                            key: _body,
                            color: const Color(0xffffffff),
                            child: staticBody
                                ? const Center(child: Text('empty content'))
                                : CustomScrollView(
                                    physics: const ClampingScrollPhysics(),
                                    slivers: [
                                      SliverOverlapInjector(
                                        handle:
                                            NestedScrollView.sliverOverlapAbsorberHandleFor(
                                              context,
                                            ),
                                      ),
                                      SliverFixedExtentList(
                                        itemExtent: 50,
                                        delegate: SliverChildBuilderDelegate(
                                          (_, i) => Text('item $i'),
                                          childCount: 60,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final outer = nested.currentState!.outerController;
            final inner = nested.currentState!.innerController;
            if (!header && inner.hasClients) {
              inner.jumpTo(inner.position.maxScrollExtent);
            } else {
              outer.jumpTo(
                header
                    ? outer.position.minScrollExtent
                    : outer.position.maxScrollExtent,
              );
            }
            await tester.pumpAndSettle();
            double contentOffset() =>
                tester.getRect(find.byKey(_body)).top -
                tester.getRect(find.byKey(_inner)).top;
            final scrollable = staticBody
                ? null
                : tester.state<ScrollableState>(
                    find.descendant(
                      of: find.byKey(_body),
                      matching: find.byType(Scrollable),
                    ),
                  );
            final sign = header ? 1.0 : -1.0;
            Future<TestGesture> drag(double distance) async {
              final gesture = await tester.startGesture(
                tester.getCenter(find.byKey(_inner)),
              );
              await gesture.moveBy(Offset(0, sign * distance));
              await tester.pump();
              return gesture;
            }

            final short = await drag(65);
            expect(state().phase, PullRefreshPhase.drag);
            final firstPull = state().visualOffset;
            await tester.pump(const Duration(milliseconds: 100));
            expect(state().visualOffset, firstPull);
            await short.cancel();
            await tester.pump();
            expect(state().phase, PullRefreshPhase.retracting);
            await tester.pumpAndSettle();
            expect(refreshes + loads, 0);
            expect(contentOffset(), closeTo(0, .001));

            final full = await drag(200);
            expect(state().phase, PullRefreshPhase.armed);
            final releaseOffset = state().visualOffset;
            await full.up();
            await tester.pump();
            expect(state().visualOffset, releaseOffset);
            for (
              var frame = 0;
              frame < 80 && state().phase != PullRefreshPhase.processing;
              frame++
            ) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            expect(state().phase, PullRefreshPhase.processing);
            expect(refreshes, header ? 1 : 0);
            expect(loads, header ? 0 : 1);
            expect(outerCalls, 0);
            await tester.pump(const Duration(milliseconds: 1200));
            if (style == PullRefreshStyle.fixed) {
              expect(contentOffset(), closeTo(0, .001));
            } else {
              expect(
                contentOffset(),
                closeTo(sign * state().visualOffset, .01),
              );
            }
            final visible = _visibleIndicator(tester);
            final refreshRect = tester.getRect(find.byKey(_inner));
            final appBarRect = tester.getRect(find.byKey(_headerBottom));
            expect(visible.height, greaterThan(0));
            expect(visible.top, greaterThanOrEqualTo(appBarRect.bottom - .01));
            expect(visible.bottom, lessThanOrEqualTo(refreshRect.bottom + .01));
            pending.complete(PullRefreshResult.success);
            for (
              var frame = 0;
              frame < 250 && state().phase != PullRefreshPhase.idle;
              frame++
            ) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            await tester.pumpAndSettle();
            expect(state().phase, PullRefreshPhase.idle);
            expect(state().result, PullRefreshResult.none);
            expect(
              phases,
              containsAllInOrder([
                PullRefreshPhase.ready,
                PullRefreshPhase.processing,
                PullRefreshPhase.result,
                PullRefreshPhase.ending,
                PullRefreshPhase.retracting,
                PullRefreshPhase.idle,
              ]),
            );
            expect(contentOffset(), closeTo(0, .001));
            if (scrollable != null) {
              expect(
                tester.state<ScrollableState>(
                  find.descendant(
                    of: find.byKey(_body),
                    matching: find.byType(Scrollable),
                  ),
                ),
                same(scrollable),
              );
            }
            final again = await drag(65);
            expect(state().phase, PullRefreshPhase.drag);
            final nextPull = state().visualOffset;
            await tester.pump(const Duration(milliseconds: 100));
            expect(state().visualOffset, nextPull);
            await again.cancel();
            await tester.pumpAndSettle();
            expect(refreshes + loads, 1);
            expect(outerCalls, 0);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
