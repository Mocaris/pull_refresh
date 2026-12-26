import 'fixed_indicator_layout.dart';
import 'indicator_style_layout.dart';

/// Blends concrete layouts without containing any style-specific rules.
class IndicatorStyleTransition {
  Map<IndicatorStyleLayout, double> _from = {const FixedIndicatorLayout(): 1};
  IndicatorStyleLayout _target = const FixedIndicatorLayout();

  Map<IndicatorStyleLayout, double> _weights(double progress) {
    final t = progress.clamp(0.0, 1.0);
    final result = <IndicatorStyleLayout, double>{
      for (final entry in _from.entries)
        if (entry.value * (1 - t) > 0) entry.key: entry.value * (1 - t),
    };
    if (t > 0) result.update(_target, (value) => value + t, ifAbsent: () => t);
    return result;
  }

  void begin(IndicatorStyleLayout target, double progress) {
    _from = _weights(progress);
    _target = target;
  }

  bool get unchanged => _from.length == 1 && _from[_target] == 1;

  IndicatorGeometry geometry(double offset, double extent, double progress) {
    var position = 0.0;
    var height = 0.0;
    for (final entry in _weights(progress).entries) {
      final geometry = entry.key.geometry(offset, extent);
      position += geometry.position * entry.value;
      height += geometry.extent * entry.value;
    }
    return (position: position, extent: height);
  }
}
