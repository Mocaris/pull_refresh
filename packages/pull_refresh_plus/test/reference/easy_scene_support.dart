enum IndicatorMode { inactive, drag, armed, ready, processing, processed, done }

class IndicatorState {
  IndicatorState({required this.actualTriggerOffset});
  IndicatorMode mode = IndicatorMode.inactive;
  double offset = 0;
  final double actualTriggerOffset;
  final notifier = ReferenceSceneNotifier();
}

class ReferenceSceneNotifier {
  final _listeners = <void Function(IndicatorMode, double)>[];
  void addModeChangeListener(void Function(IndicatorMode, double) listener) =>
      _listeners.add(listener);
  void removeModeChangeListener(
    void Function(IndicatorMode, double) listener,
  ) => _listeners.remove(listener);
  void notify(IndicatorMode mode, double offset) {
    for (final listener in List.of(_listeners)) {
      listener(mode, offset);
    }
  }
}
