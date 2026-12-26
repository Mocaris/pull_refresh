import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart'
    show MaterialApp, RefreshProgressIndicator;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

final _indicators = <(String, PullRefreshIndicator Function(bool))>[
  (
    'Default',
    (header) => header ? const PullClassicHeader() : const PullClassicFooter(),
  ),
  (
    'Classic',
    (header) => header ? const PullClassicHeader() : const PullClassicFooter(),
  ),
  (
    'Material',
    (header) =>
        header ? const PullMaterialHeader() : const PullMaterialFooter(),
  ),
  (
    'Cupertino',
    (header) =>
        header ? const PullCupertinoHeader() : const PullCupertinoFooter(),
  ),
  (
    'Bezier',
    (header) => header ? const PullBezierHeader() : const PullBezierFooter(),
  ),
  (
    'BezierCircle',
    (header) => header
        ? const PullBezierCircleHeader()
        : const PullBezierCircleFooter(),
  ),
  (
    'WaterDrop',
    (header) =>
        header ? const PullWaterDropHeader() : const PullWaterDropFooter(),
  ),
  (
    'WaterDropMaterial',
    (header) => header
        ? const PullWaterDropMaterialHeader()
        : const PullWaterDropMaterialFooter(),
  ),
  (
    'Phoenix',
    (header) => header ? const PullPhoenixHeader() : const PullPhoenixFooter(),
  ),
  (
    'Taurus',
    (header) => header ? const PullTaurusHeader() : const PullTaurusFooter(),
  ),
  (
    'Delivery',
    (header) =>
        header ? const PullDeliveryHeader() : const PullDeliveryFooter(),
  ),
];
const _boundary = ValueKey('restart pixels');

Future<List<int>> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = bytes!.buffer.asUint8List().toList();
    image.dispose();
    return result;
  }))!;
}

void main() {
  for (final (name, create) in _indicators) {
    final scene = ['Phoenix', 'Taurus', 'Delivery'].contains(name);
    for (final axisDirection in AxisDirection.values) {
      if (scene && axisDirectionToAxis(axisDirection) == Axis.horizontal) {
        continue;
      }
      for (final header in [true, false]) {
        testWidgets(
          '$name restarts without old motion: $axisDirection header=$header',
          (tester) async {
            final indicator = create(header);
            PullRefreshIndicatorState state(
              Object mode,
              double offset,
              double visual,
            ) => PullRefreshIndicatorState(
              isHeader: header,
              axisDirection: axisDirection,
              phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
              result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
              noMore: mode == PullRefreshResult.noMore,
              offset: offset,
              visualOffset: visual,
              releaseOffset: 90,
              triggerDistance: 80,
            );
            Future<void> render(
              PullRefreshIndicatorState value, {
              bool fresh = false,
            }) => tester.pumpWidget(
              MaterialApp(
                home: Center(
                  child: RepaintBoundary(
                    key: _boundary,
                    child: SizedBox(
                      width: value.axis == Axis.vertical ? 320 : 100,
                      height: value.axis == Axis.vertical ? 100 : 320,
                      child: KeyedSubtree(
                        key: ValueKey(fresh),
                        child: Builder(
                          builder: (context) => indicator.build(context, value),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            for (final outcome in [
              PullRefreshResult.success,
              PullRefreshResult.failure,
              PullRefreshResult.noMore,
              PullRefreshPhase.idle,
            ]) {
              await render(state(PullRefreshPhase.drag, 40, 20));
              if (outcome != PullRefreshPhase.idle) {
                await render(state(PullRefreshPhase.armed, 120, 90));
                await render(state(PullRefreshPhase.ready, 120, 90));
                await tester.pump(const Duration(milliseconds: 600));
                await render(state(PullRefreshPhase.processing, 80, 80));
                await tester.pump(const Duration(milliseconds: 600));
                await render(state(outcome, 80, 80));
                await tester.pump(const Duration(milliseconds: 900));
              }
              // A new pointer can arrive before the outer content has retracted.
              await render(state(PullRefreshPhase.idle, 0, 60));
              if (outcome != PullRefreshPhase.idle && name == 'Cupertino') {
                expect(find.byType(CupertinoActivityIndicator), findsNothing);
              }
              if (outcome != PullRefreshPhase.idle &&
                  name == 'WaterDropMaterial') {
                expect(
                  tester
                      .widget<RefreshProgressIndicator>(
                        find.byType(RefreshProgressIndicator),
                      )
                      .value,
                  0,
                );
              }
              final next = state(PullRefreshPhase.drag, 40, 20);
              await render(next);
              final first = await _pixels(tester);
              await tester.pump(const Duration(milliseconds: 100));
              expect(
                await _pixels(tester),
                first,
                reason:
                    '$outcome: holding the gesture must not resume old motion',
              );
              await render(next, fresh: true);
              await tester.pump();
              expect(
                await _pixels(tester),
                first,
                reason: '$outcome: a reused indicator must match a fresh pull',
              );
            }
            await tester.pumpWidget(const SizedBox.shrink());
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
