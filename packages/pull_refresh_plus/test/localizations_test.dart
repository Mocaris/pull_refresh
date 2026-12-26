import 'package:flutter/material.dart'
    show MaterialApp, Scaffold, Semantics, Text;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

const _en = PullRefreshLocalizations(Locale('en'));
const _zh = PullRefreshLocalizations(Locale('zh'));

PullRefreshIndicatorState _state({
  bool isHeader = true,
  AxisDirection direction = AxisDirection.down,
  PullRefreshPhase phase = PullRefreshPhase.idle,
  PullRefreshResult result = PullRefreshResult.none,
  bool noMore = false,
  PullRefreshLocalizations l10n = _en,
}) => PullRefreshIndicatorState(
  isHeader: isHeader,
  axisDirection: direction,
  phase: phase,
  result: result,
  noMore: noMore,
  localizations: l10n,
  offset: 0,
  triggerDistance: 80,
);

Map<CustomSemanticsAction, VoidCallback> _actions(WidgetTester tester) => tester
    .widget<Semantics>(
      find
          .descendant(
            of: find.byType(PullRefresh),
            matching: find.byType(Semantics),
          )
          .first,
    )
    .properties
    .customSemanticsActions!;

void main() {
  test('english labels cover every phase and direction', () {
    expect(_state().defaultLabel, 'Pull to refresh');
    expect(_state(isHeader: false).defaultLabel, 'Pull up to load');
    expect(
      _state(direction: AxisDirection.up).defaultLabel,
      'Pull up to refresh',
    );
    expect(
      _state(isHeader: false, direction: AxisDirection.up).defaultLabel,
      'Pull down to load',
    );
    expect(
      _state(direction: AxisDirection.right).defaultLabel,
      'Pull right to refresh',
    );
    expect(
      _state(direction: AxisDirection.left).defaultLabel,
      'Pull left to refresh',
    );
    expect(
      _state(isHeader: false, direction: AxisDirection.right).defaultLabel,
      'Pull left to load',
    );
    expect(
      _state(isHeader: false, direction: AxisDirection.left).defaultLabel,
      'Pull right to load',
    );
    for (final isHeader in [true, false]) {
      expect(
        _state(isHeader: isHeader, phase: PullRefreshPhase.armed).defaultLabel,
        isHeader ? 'Release to refresh' : 'Release to load',
      );
      expect(
        _state(isHeader: isHeader, phase: PullRefreshPhase.ready).defaultLabel,
        isHeader ? 'Ready to refresh' : 'Ready to load',
      );
      expect(
        _state(
          isHeader: isHeader,
          phase: PullRefreshPhase.processing,
        ).defaultLabel,
        isHeader ? 'Refreshing...' : 'Loading...',
      );
      expect(
        _state(
          isHeader: isHeader,
          phase: PullRefreshPhase.result,
          result: PullRefreshResult.success,
        ).defaultLabel,
        isHeader ? 'Refresh succeeded' : 'Load succeeded',
      );
      expect(
        _state(
          isHeader: isHeader,
          phase: PullRefreshPhase.result,
          result: PullRefreshResult.failure,
        ).defaultLabel,
        isHeader ? 'Refresh failed' : 'Load failed',
      );
      expect(
        _state(
          isHeader: isHeader,
          phase: PullRefreshPhase.result,
          result: PullRefreshResult.noMore,
        ).defaultLabel,
        'No more data',
      );
      expect(
        _state(isHeader: isHeader).defaultLabel == 'No more data',
        isFalse,
      );
    }
    expect(_state(noMore: true).defaultLabel, 'No more data');
    expect(
      _state(
        phase: PullRefreshPhase.retracting,
        result: PullRefreshResult.success,
      ).defaultLabel,
      'Refresh succeeded',
    );
    expect(_state(l10n: _zh).defaultLabel, '下拉刷新');
    expect(
      _state(l10n: _zh, phase: PullRefreshPhase.armed).defaultLabel,
      '松开刷新',
    );
    expect(
      _state(
        l10n: _zh,
        phase: PullRefreshPhase.result,
        result: PullRefreshResult.success,
      ).defaultLabel,
      '刷新成功',
    );
    expect(_zh.refreshSemanticLabel, '刷新');
    expect(_zh.loadSemanticLabel, '加载更多');
    expect(_en.refreshSemanticLabel, 'Refresh');
    expect(_en.loadSemanticLabel, 'Load more');
  });

  testWidgets('delegate localizes labels and semantics and follows locale', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final semantics = tester.ensureSemantics();
    late StateSetter setLocale;
    var locale = const Locale('en');
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          setLocale = setState;
          return Localizations(
            locale: locale,
            delegates: const [
              PullRefreshLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: PullRefresh(
                controller: controller,
                header: TestHeader(
                  visibility: PullRefreshVisibility.always,
                  builder: (_, state) => Text('H:${state.label}'),
                ),
                footer: TestFooter(
                  visibility: PullRefreshVisibility.always,
                  builder: (_, state) => Text('F:${state.label}'),
                ),
                onRefresh: () {},
                onLoad: () {},
                child: const SizedBox.expand(),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('H:Pull to refresh'), findsOneWidget);
    expect(find.text('F:Pull up to load'), findsOneWidget);
    expect(controller.headerState!.label, 'Pull to refresh');
    expect(controller.footerState!.label, 'Pull up to load');
    expect(_actions(tester).keys.map((a) => a.label), ['Refresh', 'Load more']);

    setLocale(() => locale = const Locale('zh'));
    await tester.pumpAndSettle();
    expect(find.text('H:下拉刷新'), findsOneWidget);
    expect(find.text('F:上拉加载'), findsOneWidget);
    expect(controller.headerState!.label, '下拉刷新');
    expect(controller.footerState!.label, '上拉加载');
    expect(_actions(tester).keys.map((a) => a.label), ['刷新', '加载更多']);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'labelBuilder wins during drag and falls back to localized label',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [PullRefreshLocalizations.delegate],
          supportedLocales: PullRefreshLocalizations.supportedLocales,
          home: Scaffold(
            body: PullRefresh(
              labelBuilder: (state) =>
                  state.phase == PullRefreshPhase.idle ? 'Custom' : null,
              header: TestHeader(
                style: PullRefreshStyle.follow,
                visibility: PullRefreshVisibility.always,
                builder: (_, state) => Text('H:${state.label}'),
              ),
              footer: TestFooter(
                style: PullRefreshStyle.follow,
                visibility: PullRefreshVisibility.always,
                builder: (_, state) => Text('F:${state.label}'),
              ),
              onRefresh: () => PullRefreshResult.success,
              onLoad: () => PullRefreshResult.success,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('H:Custom'), findsOneWidget);
      expect(find.text('F:Custom'), findsOneWidget);
      final gesture = await tester.startGesture(const Offset(400, 300));
      await gesture.moveBy(const Offset(0, 150));
      await tester.pump();
      expect(find.text('H:Release to refresh'), findsOneWidget);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(find.text('H:Custom'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('explicit semantic label overrides localized one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [PullRefreshLocalizations.delegate],
        supportedLocales: PullRefreshLocalizations.supportedLocales,
        home: Scaffold(
          body: PullRefresh(
            refreshSemanticLabel: 'Local refresh',
            onRefresh: () {},
            onLoad: () {},
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_actions(tester).keys.map((a) => a.label), [
      'Local refresh',
      'Load more',
    ]);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('without delegate labels stay Chinese fallback', (tester) async {
    final controller = PullRefreshController();
    final semantics = tester.ensureSemantics();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: Scaffold(
          body: PullRefresh(
            controller: controller,
            header: TestHeader(
              visibility: PullRefreshVisibility.always,
              builder: (_, state) => Text(state.label),
            ),
            onRefresh: () {},
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.headerState!.label, '下拉刷新');
    expect(_actions(tester).keys.map((a) => a.label), ['刷新']);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });
}
