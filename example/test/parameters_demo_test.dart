import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  final entry = find.widgetWithText(ListTile, '参数测试');
  await tester.scrollUntilVisible(
    entry,
    100,
    scrollable: find.byType(Scrollable),
  );
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  for (var i = 0; i < 150; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
}

Future<void> _dragList(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(PullRefresh)),
  );
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

ScrollController _listController(WidgetTester tester) => tester
    .widget<ListView>(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ListView),
      ),
    )
    .controller!;

void main() {
  testWidgets('parameters page exposes core parameter controls', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('参数测试'), findsOneWidget);
    for (final label in [
      'child：',
      '方向：',
      '容器阈值：',
      '自动加载：',
      'dragFactor：',
      'maxOverOffset：',
      'Header 上限：',
      'Footer 上限：',
      '弹簧：',
      '样式：',
      '执行时：',
      '层级：',
      '显示：',
      'extent：',
      '结果停留：',
      '标签：',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(
      find.textContaining('allowChildScrollWhileProcessing：false'),
      findsOneWidget,
    );
  });

  testWidgets('parameters page locks child scroll until task finishes', (
    tester,
  ) async {
    await _open(tester);
    await tester.ensureVisible(find.text('程序化刷新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('程序化刷新'));
    await tester.pump();
    final controller = _listController(tester);
    await _dragList(tester, -150);
    expect(controller.offset, 0);
    await _finish(tester);
    await _dragList(tester, -150);
    expect(controller.offset, greaterThan(0));
  });

  testWidgets('parameters page allows child scroll when enabled', (
    tester,
  ) async {
    await _open(tester);
    final chip = find.text('允许任务期间滚动');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pump();
    await tester.ensureVisible(find.text('程序化刷新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('程序化刷新'));
    await tester.pump();
    final controller = _listController(tester);
    await _dragList(tester, -150);
    expect(controller.offset, greaterThan(0));
    await _finish(tester);
  });
}
