import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _indicator(BuildContext context, PullRefreshIndicatorState state) =>
    const SizedBox();

Widget _list(ScrollController controller, {void Function()? onTap}) =>
    ListView.builder(
      controller: controller,
      itemExtent: 50,
      itemCount: 80,
      itemBuilder: (_, index) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: index == 0 ? onTap : null,
        child: Text('item $index'),
      ),
    );

Future<void> _dragList(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(const Offset(200, 300));
  await gesture.moveBy(Offset(0, distance));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('child scroll stays free during a task by default', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onRefresh: () => pending.future,
        child: _list(scroll),
      ),
    );
    final task = controller.callRefresh();
    await tester.pumpAndSettle();
    expect(controller.headerState!.phase, PullRefreshPhase.processing);
    await _dragList(tester, -150);
    expect(scroll.offset, greaterThan(0));
    pending.complete();
    await tester.pumpAndSettle();
    await task;
  });

  testWidgets('disabling child scroll blocks drags but keeps taps', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    var taps = 0;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        allowChildScrollWhileProcessing: false,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onRefresh: () => pending.future,
        child: _list(scroll, onTap: () => taps++),
      ),
    );
    final task = controller.callRefresh();
    await tester.pumpAndSettle();
    expect(controller.headerState!.phase, PullRefreshPhase.processing);

    await _dragList(tester, -150);
    expect(scroll.offset, 0);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 300)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    await tester.tap(find.text('item 0'));
    await tester.pump();
    expect(taps, 1);

    pending.complete();
    await tester.pumpAndSettle();
    await task;
    await _dragList(tester, -150);
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('disabling child scroll also locks during a load', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        allowChildScrollWhileProcessing: false,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onLoad: () => pending.future,
        child: _list(scroll),
      ),
    );
    final task = controller.callLoad();
    await tester.pumpAndSettle();
    expect(controller.footerState!.phase, PullRefreshPhase.processing);
    await _dragList(tester, -150);
    expect(scroll.offset, 0);
    pending.complete();
    await tester.pumpAndSettle();
    await task;
    await _dragList(tester, -150);
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets(
    'reversing a header pull cancels it without scrolling the child',
    (tester) async {
      final controller = PullRefreshController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: const PullRefreshHeader(builder: _indicator),
          footer: const PullRefreshFooter(builder: _indicator),
          onRefresh: () async {},
          child: _list(scroll),
        ),
      );
      final gesture = await tester.startGesture(const Offset(200, 250));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();
      expect(controller.headerState!.offset, greaterThan(0));
      expect(scroll.offset, 0);
      await gesture.moveBy(const Offset(0, -220));
      await tester.pump();
      expect(scroll.offset, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      await _dragList(tester, -150);
      expect(scroll.offset, greaterThan(0));
    },
  );

  testWidgets('reversing a footer pull does not scroll the child back', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onLoad: () async {},
        child: _list(scroll),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final max = scroll.offset;
    expect(max, greaterThan(0));
    final gesture = await tester.startGesture(const Offset(200, 300));
    await gesture.moveBy(const Offset(0, -120));
    await tester.pump();
    expect(controller.footerState!.offset, greaterThan(0));
    await gesture.moveBy(const Offset(0, 220));
    await tester.pump();
    expect(scroll.offset, max);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scroll.offset, max);
  });

  testWidgets('gesture tasks keep the child locked until retraction ends', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        allowChildScrollWhileProcessing: false,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onRefresh: () => pending.future,
        onLoad: () => pending.future,
        child: _list(scroll),
      ),
    );
    final pull = await tester.startGesture(const Offset(200, 200));
    await pull.moveBy(const Offset(0, 160));
    await tester.pump();
    await pull.up();
    await tester.pumpAndSettle();
    expect(controller.headerState!.phase, PullRefreshPhase.processing);
    await _dragList(tester, -150);
    expect(scroll.offset, 0);
    pending.complete();
    await tester.pumpAndSettle();
    await _dragList(tester, -150);
    expect(scroll.offset, greaterThan(0));

    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final max = scroll.offset;
    final loadPending = Completer<void>();
    // Reuse the page with a fresh task by replacing its callback target.
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        allowChildScrollWhileProcessing: false,
        header: const PullRefreshHeader(builder: _indicator),
        footer: const PullRefreshFooter(builder: _indicator),
        onRefresh: () async {},
        onLoad: () => loadPending.future,
        child: _list(scroll),
      ),
    );
    final load = await tester.startGesture(const Offset(200, 320));
    await load.moveBy(const Offset(0, -160));
    await tester.pump();
    await load.up();
    await tester.pumpAndSettle();
    expect(controller.footerState!.phase, PullRefreshPhase.processing);
    await _dragList(tester, 150);
    expect(scroll.offset, max);
    loadPending.complete();
    await tester.pumpAndSettle();
    await _dragList(tester, 150);
    expect(scroll.offset, lessThan(max));
  });
}
