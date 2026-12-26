import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _open(WidgetTester tester, String title) async {
  await tester.pumpWidget(const MyApp());
  final entry = find.widgetWithText(ListTile, title);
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1200));
  await tester.pumpAndSettle();
}

Future<TestGesture> _drag(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(PullRefresh)),
  );
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

Future<void> _pull(WidgetTester tester, double dy) async {
  final gesture = await _drag(tester, dy);
  await gesture.up();
  await _finish(tester);
}

ScrollController _scroll(WidgetTester tester) => tester
    .widget<ListView>(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ListView),
      ),
    )
    .controller!;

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

void main() {
  testWidgets('controller page triggers tasks, listens and resets noMore', (
    tester,
  ) async {
    await _open(tester, 'Controller 控制');
    expect(find.text('Header：idle · none'), findsOneWidget);
    await tester.tap(find.text('程序化刷新'));
    await tester.pump();
    expect(find.textContaining('Header：processing'), findsOneWidget);
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);
    for (var loads = 1; loads <= 3; loads++) {
      await tester.tap(find.text('程序化加载'));
      await _finish(tester);
      expect(find.text('刷新次数：1 · 加载次数：$loads'), findsOneWidget);
    }
    expect(find.text('Footer：idle · noMore'), findsOneWidget);
    await tester.tap(find.text('程序化加载'));
    await tester.pumpAndSettle();
    expect(find.text('刷新次数：1 · 加载次数：3'), findsOneWidget);
    await tester.tap(find.text('重置 noMore'));
    await tester.pumpAndSettle();
    expect(find.text('Footer：idle · none'), findsOneWidget);
    await tester.tap(find.text('程序化加载'));
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：1'), findsOneWidget);
    await _pull(tester, 150);
    expect(find.text('刷新次数：2 · 加载次数：0'), findsOneWidget);
  });

  testWidgets('controller page buttons respect the shared task lock', (
    tester,
  ) async {
    await _open(tester, 'Controller 控制');
    await tester.tap(find.text('程序化刷新'));
    await tester.pump();
    await tester.tap(find.text('程序化加载'));
    await tester.pump();
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);
    expect(find.text('Header：idle · none'), findsOneWidget);
  });

  testWidgets('controller page can close during a pending task', (
    tester,
  ) async {
    await _open(tester, 'Controller 控制');
    await tester.tap(find.text('程序化刷新'));
    await tester.pump();
    await tester.pageBack();
    await _finish(tester);
    expect(find.text('刷新加载示例'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'trigger page has independent thresholds and reach-before-release behavior',
    (tester) async {
      await _open(tester, '独立触发配置');
      await _select(tester, '刷新阈值：', '40 px');
      await _select(tester, '加载阈值：', '160 px');
      final refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
      expect(refresh.header!.triggerDistance, 40);
      expect(refresh.footer!.triggerDistance, 160);
      await _pull(tester, 100);
      expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);
      await tester.tap(find.text('滚到底部'));
      await tester.pumpAndSettle();
      await _pull(tester, -100);
      expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);
      await tester.tap(find.text('回到顶部'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('刷新达到即触发'));
      await tester.pumpAndSettle();
      final gesture = await _drag(tester, 100);
      expect(find.text('刷新次数：2 · 加载次数：0'), findsOneWidget);
      expect(find.text('正在刷新'), findsOneWidget);
      await gesture.up();
      await _finish(tester);
      expect(find.text('刷新次数：2 · 加载次数：0'), findsOneWidget);
      await _select(tester, '加载阈值：', '40 px');
      await tester.tap(find.text('加载达到即触发'));
      await tester.tap(find.text('滚到底部'));
      await tester.pumpAndSettle();
      final load = await _drag(tester, -100);
      expect(find.text('刷新次数：2 · 加载次数：1'), findsOneWidget);
      await load.up();
      await _finish(tester);
      expect(find.text('刷新次数：2 · 加载次数：1'), findsOneWidget);
    },
  );

  for (final header in [true, false]) {
    for (final onEdge in [true, false]) {
      testWidgets(
        'trigger page supports independent edge-start restriction: header=$header onEdge=$onEdge',
        (tester) async {
          await _open(tester, '独立触发配置');
          if (onEdge) {
            await _select(tester, header ? '刷新起点：' : '加载起点：', '仅边界起点');
          }
          final scroll = _scroll(tester);
          scroll.jumpTo(header ? 100 : scroll.position.maxScrollExtent - 100);
          await tester.pumpAndSettle();
          await _pull(tester, header ? 250 : -250);
          final first = onEdge ? 0 : 1;
          expect(
            find.text(
              '刷新次数：${header ? first : 0} · 加载次数：${header ? 0 : first}',
            ),
            findsOneWidget,
          );
          scroll.jumpTo(header ? 0 : scroll.position.maxScrollExtent);
          await tester.pumpAndSettle();
          await _pull(tester, header ? 200 : -200);
          expect(
            find.text(
              '刷新次数：${header ? first + 1 : 0} · 加载次数：${header ? 0 : first + 1}',
            ),
            findsOneWidget,
          );
        },
      );
    }
  }

  testWidgets('auto-load page loads near end, locks noMore and resets', (
    tester,
  ) async {
    await _open(tester, '自动加载');
    expect(find.text('刷新次数：0 · 加载次数：0 · 数据条数：20'), findsOneWidget);
    for (var loads = 1; loads <= 3; loads++) {
      await tester.tap(find.text('接近底部'));
      await _finish(tester);
      expect(
        find.text('刷新次数：0 · 加载次数：$loads · 数据条数：${20 + loads * 10}'),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('刷新次数：0 · 加载次数：$loads · 数据条数：${20 + loads * 10}'),
        findsOneWidget,
      );
    }
    expect(find.text('Footer 状态：idle · noMore'), findsOneWidget);
    await tester.tap(find.text('接近底部'));
    await _finish(tester);
    expect(find.text('刷新次数：0 · 加载次数：3 · 数据条数：50'), findsOneWidget);
    await tester.tap(find.text('重置 noMore'));
    await tester.pumpAndSettle();
    expect(find.text('Footer 状态：idle · none'), findsOneWidget);
    await tester.tap(find.text('接近底部'));
    await _finish(tester);
    expect(find.text('刷新次数：0 · 加载次数：1 · 数据条数：60'), findsOneWidget);
  });

  testWidgets(
    'auto-load page can disable automation while keeping manual pull loading',
    (tester) async {
      await _open(tester, '自动加载');
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).autoLoadDistance,
        isNull,
      );
      await tester.tap(find.text('滚到底部'));
      await _finish(tester);
      expect(find.text('刷新次数：0 · 加载次数：0 · 数据条数：20'), findsOneWidget);
      await _pull(tester, -200);
      expect(find.text('刷新次数：0 · 加载次数：1 · 数据条数：30'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await _select(tester, '距底部触发距离：', '240 px');
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).autoLoadDistance,
        240,
      );
      await tester.tap(find.text('接近底部'));
      await _finish(tester);
      expect(find.text('刷新次数：0 · 加载次数：2 · 数据条数：40'), findsOneWidget);
    },
  );

  testWidgets('auto-load page refresh restores data and loading', (
    tester,
  ) async {
    await _open(tester, '自动加载');
    await tester.tap(find.text('接近底部'));
    await _finish(tester);
    final scroll = _scroll(tester);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    await _pull(tester, 150);
    expect(find.text('刷新次数：1 · 加载次数：0 · 数据条数：20'), findsOneWidget);
    await tester.tap(find.text('接近底部'));
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：1 · 数据条数：30'), findsOneWidget);
  });

  for (final title in ['Controller 控制', '独立触发配置', '自动加载']) {
    testWidgets('feature page fits narrow screen and returns to menu: $title', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _open(tester, title);
      expect(tester.getSize(find.byType(PullRefresh)).height, greaterThan(100));
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('刷新加载示例'), findsOneWidget);
    });
  }
}
