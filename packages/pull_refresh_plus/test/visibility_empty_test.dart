import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

const _indicatorKey = ValueKey('contentEmpty indicator');

PullRefreshFooter _footer() => TestFooter(
  style: PullRefreshStyle.follow,
  visibility: PullRefreshVisibility.contentEmpty,
  builder: (_, state) => Text(state.label, key: _indicatorKey),
);

void main() {
  testWidgets(
    'contentEmpty shows on static content and stops when content scrolls',
    (tester) async {
      await _mount(
        tester,
        PullRefresh(
          footer: _footer(),
          header: TestHeader(
            visibility: PullRefreshVisibility.contentEmpty,
            builder: (_, state) => Text('header ${state.label}'),
          ),
          onLoad: () => PullRefreshResult.success,
          onRefresh: () => PullRefreshResult.success,
          child: const Center(child: Text('static content')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_indicatorKey), findsOneWidget);
      expect(find.textContaining('header 下拉刷新'), findsOneWidget);

      await _mount(
        tester,
        PullRefresh(
          footer: _footer(),
          onLoad: () => PullRefreshResult.success,
          child: ListView.builder(
            itemExtent: 50,
            itemCount: 30,
            itemBuilder: (_, index) => Text('item $index'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_indicatorKey), findsNothing);
    },
  );

  testWidgets('contentEmpty follows dynamic content extent changes', (
    tester,
  ) async {
    var count = 30;
    late StateSetter update;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return PullRefresh(
            footer: _footer(),
            onLoad: () => PullRefreshResult.success,
            child: ListView.builder(
              itemExtent: 50,
              itemCount: count,
              itemBuilder: (_, index) => Text('item $index'),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsNothing);

    update(() => count = 3);
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsOneWidget);

    update(() => count = 30);
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('contentEmpty falls back to onDrag while content scrolls', (
    tester,
  ) async {
    await _mount(
      tester,
      PullRefresh(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          visibility: PullRefreshVisibility.contentEmpty,
          builder: (_, state) => Text(state.label, key: _indicatorKey),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: ListView.builder(
          itemExtent: 50,
          itemCount: 30,
          itemBuilder: (_, index) => Text('item $index'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsNothing);
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump();
    expect(find.byKey(_indicatorKey), findsOneWidget);
    expect(find.text('松开刷新'), findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byKey(_indicatorKey), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
