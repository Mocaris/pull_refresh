import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/refresh_demo/nested_refresh_page.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _select(WidgetTester tester, String edge, String label) async {
  await tester.tap(find.byKey(ValueKey('nested-$edge')));
  await tester.pumpAndSettle();
  final option = find.text(label).last;
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> _pull(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(PullRefresh)),
  );
  await gesture.moveBy(Offset(0, distance.sign * 20));
  await tester.pump();
  await gesture.moveBy(Offset(0, distance - distance.sign * 20));
  await tester.pump();
  await gesture.up();
  await tester.pump();
  // Include both the callback delay and the indicator's result/recovery phases.
  for (var i = 0; i < 150; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
}

void main() {
  for (final inBody in [false, true]) {
    testWidgets('nested inBody=$inBody selects indicators independently', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: NestedRefreshPage(refreshInBody: inBody)),
      );
      await tester.pumpAndSettle();
      final nested = tester.state<NestedScrollViewState>(
        find.byType(NestedScrollView),
      );
      nested.innerController.jumpTo(100);
      await tester.pumpAndSettle();
      final outerOffset = nested.outerController.offset;
      final innerOffset = nested.innerController.offset;
      PullRefresh refresh() => tester.widget(find.byType(PullRefresh));
      for (final option in <(String, PullRefreshHeader, PullRefreshFooter)>[
        ('Classic', const PullClassicHeader(), const PullClassicFooter()),
        ('Material', const PullMaterialHeader(), const PullMaterialFooter()),
        ('Cupertino', const PullCupertinoHeader(), const PullCupertinoFooter()),
        ('Bezier', const PullBezierHeader(), const PullBezierFooter()),
        (
          'BezierCircle',
          const PullBezierCircleHeader(),
          const PullBezierCircleFooter(),
        ),
        ('WaterDrop', const PullWaterDropHeader(), const PullWaterDropFooter()),
        (
          'WaterDropMaterial',
          const PullWaterDropMaterialHeader(),
          const PullWaterDropMaterialFooter(),
        ),
        ('Phoenix', const PullPhoenixHeader(), const PullPhoenixFooter()),
        ('Taurus', const PullTaurusHeader(), const PullTaurusFooter()),
        ('Delivery', const PullDeliveryHeader(), const PullDeliveryFooter()),
        (
          '默认',
          const PullClassicHeader(style: PullRefreshStyle.follow),
          const PullClassicFooter(style: PullRefreshStyle.follow),
        ),
      ]) {
        final oldFooter = refresh().footer;
        await _select(tester, 'Header', option.$1);
        expect(refresh().header!.runtimeType, option.$2.runtimeType);
        expect(refresh().header!.style, option.$2.style);
        expect(refresh().footer, same(oldFooter));
        final oldHeader = refresh().header;
        await _select(tester, 'Footer', option.$1);
        expect(refresh().footer!.runtimeType, option.$3.runtimeType);
        expect(refresh().footer!.style, option.$3.style);
        expect(refresh().header, same(oldHeader));
        expect(tester.state(find.byType(NestedScrollView)), same(nested));
        expect(nested.outerController.offset, outerOffset);
        expect(nested.innerController.offset, innerOffset);
      }

      await tester.tap(find.widgetWithText(Tab, '空内容'));
      await tester.pumpAndSettle();
      await _select(tester, 'Header', 'WaterDrop');
      await _select(tester, 'Footer', 'Material');
      expect(find.textContaining('NestedScrollView 中的普通组件'), findsOneWidget);
      nested.outerController.jumpTo(0);
      await tester.pumpAndSettle();
      await _pull(tester, 200);
      expect(find.text('刷新 1 次 · 加载 0 次'), findsOneWidget);
      nested.outerController.jumpTo(
        nested.outerController.position.maxScrollExtent,
      );
      await tester.pumpAndSettle();
      await _pull(tester, -200);
      expect(find.text('刷新 1 次 · 加载 1 次'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nested inBody=$inBody selectors fit a narrow screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(home: NestedRefreshPage(refreshInBody: inBody)),
      );
      await tester.pumpAndSettle();
      await _select(tester, 'Header', 'WaterDropMaterial');
      await _select(tester, 'Footer', 'BezierCircle');
      expect(tester.takeException(), isNull);
    });
  }
}
