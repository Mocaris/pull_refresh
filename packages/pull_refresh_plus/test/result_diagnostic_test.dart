import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicator_notifier.dart';

class _PrivateResult {
  @override
  String toString() => throw StateError('Do not print callback data');
}

void main() {
  for (final header in [true, false]) {
    for (final asynchronous in [true, false]) {
      testWidgets('result diagnostics: header=$header async=$asynchronous', (
        tester,
      ) async {
        final messages = <String?>[];
        final originalPrint = debugPrint;
        debugPrint = (message, {wrapWidth}) => messages.add(message);
        try {
          for (final value in <Object?>[
            null,
            ...PullRefreshResult.values,
            false,
            0,
            'private callback data',
            _PrivateResult(),
          ]) {
            messages.clear();
            final notifier = PullRefreshIndicatorNotifier();
            PullRefreshResult? ended;
            final invalid = value != null && value is! PullRefreshResult;
            final unsupported = header && value == PullRefreshResult.noMore;
            final expected = unsupported
                ? PullRefreshResult.failure
                : value is PullRefreshResult
                ? value
                : PullRefreshResult.success;
            final task = notifier.run(
              isHeader: header,
              indicator: PullClassicHeader(
                completeDuration: Duration.zero,
                onEnd: (state) {
                  ended = state.result;
                },
              ),
              task: () => asynchronous ? Future<Object?>.value(value) : value,
              state: () => PullRefreshIndicatorState(
                isHeader: header,
                offset: 0,
                triggerDistance: 80,
                phase: notifier.phase,
                result: notifier.result,
              ),
            );
            await tester.pumpAndSettle();
            await task;
            expect(ended, expected);
            expect(notifier.busy, isFalse);
            expect(notifier.result, expected);
            expect(
              notifier.noMore,
              !header && value == PullRefreshResult.noMore,
            );
            expect(messages, hasLength(invalid || unsupported ? 1 : 0));
            if (invalid || unsupported) {
              expect(
                messages.single,
                contains(header ? 'onRefresh' : 'onLoad'),
              );
              expect(messages.single, isNot(contains('private callback data')));
            }
            if (invalid) {
              expect(messages.single, contains('${value.runtimeType}'));
            }
            expect(tester.takeException(), isNull);
            notifier.dispose();
          }
        } finally {
          debugPrint = originalPrint;
        }
      });
    }
  }
}
