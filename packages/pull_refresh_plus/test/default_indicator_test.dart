import 'package:flutter/material.dart'
    show CircularProgressIndicator, Icons, MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/default_indicator.dart';

void main() {
  for (final isHeader in [true, false]) {
    for (final disableAnimations in [false, true]) {
      testWidgets(
        'default icon changes without fading or resizing: header=$isHeader disabled=$disableAnimations',
        (tester) async {
          Future<void> render(Object mode) => tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: disableAnimations),
                child: DefaultPullIndicator(
                  state: PullRefreshIndicatorState(
                    isHeader: isHeader,
                    phase: mode is PullRefreshPhase
                        ? mode
                        : PullRefreshPhase.result,
                    result: mode is PullRefreshResult
                        ? mode
                        : PullRefreshResult.none,
                    noMore: mode == PullRefreshResult.noMore,
                    offset: mode == PullRefreshPhase.drag ? 40 : 80,
                    triggerDistance: 80,
                  ),
                ),
              ),
            ),
          );
          await render(PullRefreshPhase.drag);
          final progress = tester.element(
            find.byType(CircularProgressIndicator),
          );
          await render(PullRefreshPhase.armed);
          expect(
            tester.element(find.byType(CircularProgressIndicator)),
            same(progress),
          );
          expect(
            tester
                .widget<CircularProgressIndicator>(
                  find.byType(CircularProgressIndicator),
                )
                .value,
            1,
          );
          await render(PullRefreshPhase.ready);
          final running = tester.element(
            find.byType(CircularProgressIndicator),
          );
          await render(PullRefreshPhase.processing);
          expect(
            tester.element(find.byType(CircularProgressIndicator)),
            same(running),
          );
          for (final mode in <Object>[
            PullRefreshPhase.idle,
            PullRefreshPhase.drag,
            PullRefreshPhase.armed,
            PullRefreshPhase.ready,
            PullRefreshPhase.processing,
            PullRefreshResult.success,
            PullRefreshResult.failure,
            PullRefreshResult.noMore,
          ]) {
            await render(mode);
            final spinning =
                mode == PullRefreshPhase.drag ||
                mode == PullRefreshPhase.armed ||
                mode == PullRefreshPhase.ready ||
                mode == PullRefreshPhase.processing;
            final icon = spinning
                ? find.byType(CircularProgressIndicator)
                : find.byType(Icon);
            expect(icon, findsOneWidget);
            expect(
              tester.getSize(
                find.ancestor(of: icon, matching: find.byType(SizedBox)).first,
              ),
              const Size(20, 20),
            );
            if (spinning) {
              expect(
                tester.widget<CircularProgressIndicator>(icon).value,
                mode == PullRefreshPhase.ready ||
                        mode == PullRefreshPhase.processing
                    ? isNull
                    : mode == PullRefreshPhase.drag
                    ? .5
                    : 1,
              );
            } else {
              expect(find.byType(CircularProgressIndicator), findsNothing);
              expect(tester.widget<Icon>(icon).icon, switch (mode) {
                PullRefreshResult.success => Icons.check,
                PullRefreshResult.failure => Icons.error_outline,
                PullRefreshResult.noMore => Icons.done_all,
                _ => isHeader ? Icons.arrow_downward : Icons.arrow_upward,
              });
            }
            for (final type in [
              AnimatedSwitcher,
              AnimatedOpacity,
              FadeTransition,
              Opacity,
            ]) {
              expect(
                find.descendant(
                  of: find.byType(DefaultPullIndicator),
                  matching: find.byType(type),
                ),
                findsNothing,
              );
            }
          }
        },
      );
    }
  }
}
