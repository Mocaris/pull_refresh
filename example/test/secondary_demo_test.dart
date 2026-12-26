import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  final entry = find.widgetWithText(ListTile, '二楼');
  await tester.scrollUntilVisible(
    entry,
    100,
    scrollable: find.byType(Scrollable),
  );
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String label, String value) async {
  await tester.tap(
    find.descendant(
      of: find.widgetWithText(Row, label),
      matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
    ),
  );
  await tester.pumpAndSettle();
  final option = find.text(value).last;
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1200));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('drag past secondary threshold opens panel instead of refresh', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('主页面内容'), findsOneWidget);
    expect(find.text('刷新次数：0 · 加载次数：0'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PullRefresh)),
    );
    await gesture.moveBy(const Offset(0, 240));
    await tester.pump();
    expect(find.textContaining('二楼页面 · armed'), findsOneWidget);
    expect(find.textContaining('二楼页面 · open'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    expect(find.text('刷新次数：0 · 加载次数：0'), findsOneWidget);

    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 ·'), findsNothing);

    final refresh = await tester.startGesture(
      tester.getCenter(find.byType(PullRefresh)),
    );
    await refresh.moveBy(const Offset(0, 130));
    await tester.pump();
    await refresh.up();
    await tester.pump();
    expect(find.text('正在刷新'), findsOneWidget);
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pickers, programmatic open and drag close work together', (
    tester,
  ) async {
    await _open(tester);
    var pull = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(pull.secondaryHeader!.triggerDistance, 160);
    expect(pull.secondaryHeader!.extent, 320);
    expect(pull.secondaryHeader!.closeTriggerDistance, 70);

    await _select(tester, '二楼阈值：', '200 px');
    await _select(tester, '二楼高度：', '视口');
    await _select(tester, '关闭回缩：', '90 px');
    pull = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(pull.secondaryHeader!.triggerDistance, 200);
    expect(pull.secondaryHeader!.extent, isNull);
    expect(pull.secondaryHeader!.closeTriggerDistance, 90);

    await tester.tap(find.text('打开二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    await tester.tap(find.text('关闭二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 ·'), findsNothing);

    await tester.tap(find.text('打开二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    expect(find.text('二楼列表项 1'), findsOneWidget);
    final listDrag = await tester.startGesture(
      tester.getCenter(find.text('二楼列表项 1')),
    );
    await listDrag.moveBy(const Offset(0, -120));
    await tester.pump();
    await listDrag.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    expect(find.text('二楼列表项 1'), findsNothing);

    final close = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('secondary-drag-handle'))),
    );
    await close.moveBy(const Offset(0, -130));
    await tester.pump();
    expect(find.textContaining('二楼页面 · closing'), findsOneWidget);
    await close.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 ·'), findsNothing);
    expect(find.text('刷新次数：0 · 加载次数：0'), findsOneWidget);

    await tester.tap(find.text('打开二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    await tester.tap(find.text('关闭二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 ·'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo works without onRefresh and back closes the panel first', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.widgetWithText(FilterChip, '普通刷新回调'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<PullRefresh>(find.byType(PullRefresh)).onRefresh,
      isNull,
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PullRefresh)),
    );
    await gesture.moveBy(const Offset(0, 250));
    await tester.pump();
    expect(find.textContaining('二楼页面 · armed'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    expect(find.text('刷新次数：0 · 加载次数：0'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PullRefresh), findsOneWidget);
    expect(find.textContaining('二楼页面 ·'), findsNothing);
    expect(find.text('刷新次数：0 · 加载次数：0'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('刷新加载示例'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secondary page fits a narrow screen and returns to menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _open(tester);
    expect(find.text('二楼阈值：'), findsOneWidget);
    expect(find.text('二楼高度：'), findsOneWidget);
    expect(find.text('关闭回缩：'), findsOneWidget);
    expect(tester.getSize(find.byType(PullRefresh)).height, greaterThan(100));
    await tester.tap(find.text('打开二楼'));
    await tester.pumpAndSettle();
    expect(find.textContaining('二楼页面 · open'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('刷新加载示例'), findsOneWidget);
  });
}
