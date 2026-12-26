import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class CustomIndicatorPage extends StatefulWidget {
  const CustomIndicatorPage({super.key});

  @override
  State<CustomIndicatorPage> createState() => _CustomIndicatorPageState();
}

class _CustomIndicatorPageState extends State<CustomIndicatorPage>
    with TickerProviderStateMixin {
  late final _headerAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late final _footerAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  PullRefreshStyle _headerStyle = PullRefreshStyle.follow;
  PullRefreshStyle _footerStyle = PullRefreshStyle.follow;
  PullRefreshStyle? _processingStyle;
  IndicatorPosition _headerPosition = IndicatorPosition.above;
  IndicatorPosition _footerPosition = IndicatorPosition.behind;
  PullRefreshVisibility _footerVisibility = PullRefreshVisibility.onDrag;
  _IndicatorAppearance _headerAppearance = _IndicatorAppearance.custom;
  _IndicatorAppearance _footerAppearance = _IndicatorAppearance.custom;
  int _refreshes = 0;
  int _loads = 0;
  bool _hasMore = true;

  @override
  void dispose() {
    _headerAnimation.dispose();
    _footerAnimation.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _refreshes++;
      _loads = 0;
      _hasMore = true;
    });
  }

  Future<void> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _loads++;
      _hasMore = _loads < 3;
    });
  }

  Widget _stylePicker(
    String label,
    PullRefreshStyle? value,
    ValueChanged<PullRefreshStyle?> onChanged, {
    bool allowInherit = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label：'),
        DropdownButton<PullRefreshStyle>(
          value: value,
          items: [
            if (allowInherit) const DropdownMenuItem(child: Text('沿用当前样式')),
            for (final style in PullRefreshStyle.values)
              DropdownMenuItem(value: style, child: Text(style.name)),
          ],
          onChanged: (value) {
            if (value != null || allowInherit) setState(() => onChanged(value));
          },
        ),
      ],
    );
  }

  Widget _positionPicker(
    String label,
    IndicatorPosition value,
    ValueChanged<IndicatorPosition> onChanged,
  ) => SizedBox(
    width: 160,
    child: Row(
      children: [
        Flexible(
          child: Text(
            '$label 布局：',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          child: DropdownButton<IndicatorPosition>(
            isExpanded: true,
            value: value,
            items: [
              for (final position in [
                IndicatorPosition.above,
                IndicatorPosition.behind,
              ])
                DropdownMenuItem(
                  value: position,
                  child: Text(
                    position.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => onChanged(value));
            },
          ),
        ),
      ],
    ),
  );

  Widget _appearancePicker(
    String label,
    _IndicatorAppearance value,
    ValueChanged<_IndicatorAppearance> onChanged,
  ) => SizedBox(
    width: 300,
    child: Row(
      children: [
        Text('$label：'),
        Expanded(
          child: DropdownButton<_IndicatorAppearance>(
            isExpanded: true,
            value: value,
            items: [
              for (final appearance in _IndicatorAppearance.values)
                DropdownMenuItem(
                  value: appearance,
                  child: Text(
                    appearance.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => onChanged(value));
            },
          ),
        ),
      ],
    ),
  );

  PullRefreshHeader _createHeader() {
    final appearance = _headerAppearance;
    final style = _headerStyle;
    final visibility = PullRefreshVisibility.onDrag;
    return switch (appearance) {
      _IndicatorAppearance.custom => _DemoHeader(
        controller: _headerAnimation,
        disableAnimations: MediaQuery.disableAnimationsOf(context),
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.classic => PullClassicHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.material => PullMaterialHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.cupertino => PullCupertinoHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.bezier => PullBezierHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.bezierCircle => PullBezierCircleHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.waterDrop => PullWaterDropHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.waterDropMaterial => PullWaterDropMaterialHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.phoenix => PullPhoenixHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.taurus => PullTaurusHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.delivery => PullDeliveryHeader(
        style: style,
        position: _headerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
    };
  }

  PullRefreshFooter _createFooter() {
    final appearance = _footerAppearance;
    final style = _footerStyle;
    final visibility = _footerVisibility;
    return switch (appearance) {
      _IndicatorAppearance.custom => _DemoFooter(
        controller: _footerAnimation,
        disableAnimations: MediaQuery.disableAnimationsOf(context),
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.classic => PullClassicFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.material => PullMaterialFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.cupertino => PullCupertinoFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.bezier => PullBezierFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.bezierCircle => PullBezierCircleFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.waterDrop => PullWaterDropFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.waterDropMaterial => PullWaterDropMaterialFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.phoenix => PullPhoenixFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.taurus => PullTaurusFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
      _IndicatorAppearance.delivery => PullDeliveryFooter(
        style: style,
        position: _footerPosition,
        processingStyle: _processingStyle,
        visibility: visibility,
      ),
    };
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 16,
            children: [
              _appearancePicker('Header 外观', _headerAppearance, (value) {
                _headerAppearance = value;
                _headerStyle = value.defaultStyle ?? PullRefreshStyle.follow;
                _processingStyle = null;
              }),
              _appearancePicker('Footer 外观', _footerAppearance, (value) {
                _footerAppearance = value;
                _footerStyle = value.defaultStyle ?? PullRefreshStyle.follow;
                _processingStyle = null;
              }),
              _stylePicker(
                'Header',
                _headerStyle,
                (value) => _headerStyle = value!,
              ),
              _stylePicker(
                'Footer',
                _footerStyle,
                (value) => _footerStyle = value!,
              ),
              _positionPicker(
                'Header',
                _headerPosition,
                (value) => _headerPosition = value,
              ),
              _positionPicker(
                'Footer',
                _footerPosition,
                (value) => _footerPosition = value,
              ),
              _stylePicker(
                '执行时',
                _processingStyle,
                (value) => _processingStyle = value,
                allowInherit: true,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Footer 显示：'),
                    Flexible(
                      child: DropdownButton<PullRefreshVisibility>(
                        isExpanded: true,
                        value: _footerVisibility,
                        items: [
                          for (final visibility in PullRefreshVisibility.values)
                            DropdownMenuItem(
                              value: visibility,
                              child: Text(
                                visibility.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _footerVisibility = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _hasMore = false),
                child: const Text('设置 noMore'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _hasMore = true;
                  _loads = 0;
                }),
                child: const Text('重置 noMore'),
              ),
            ],
          ),
        ),
        Expanded(
          child: PullRefresh(
            onRefresh: _refresh,
            onLoad: _load,
            hasMore: _hasMore,
            header: _createHeader(),
            footer: _createFooter(),
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: Center(
                child: Text(
                  '普通不可滑动组件\n\n刷新次数：$_refreshes\n加载次数：$_loads\n\n'
                  '加载状态：${_hasMore ? '可加载' : 'noMore'}\n'
                  '拉得越远，阻力越大；松手后平滑回落。\n'
                  'Header / Footer 可独立切换外观和布局。\n'
                  '动画由各指示器实现，结果按所选风格收起。\n'
                  '加载三次后没有更多数据。',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('自定义指示器')),
    body: SafeArea(top: false, child: _buildContent(context)),
  );
}

enum _IndicatorAppearance {
  custom('自定义缩放'),
  classic('Classic'),
  material('Material'),
  cupertino('Cupertino'),
  bezier('Bezier'),
  bezierCircle('BezierCircle'),
  waterDrop('WaterDrop'),
  waterDropMaterial('WaterDropMaterial'),
  phoenix('Phoenix'),
  taurus('Taurus'),
  delivery('Delivery');

  const _IndicatorAppearance(this.label);
  final String label;

  PullRefreshStyle? get defaultStyle => switch (this) {
    custom => null,
    classic => const PullClassicHeader().style,
    material => const PullMaterialHeader().style,
    cupertino => const PullCupertinoHeader().style,
    bezier => const PullBezierHeader().style,
    bezierCircle => const PullBezierCircleHeader().style,
    waterDrop => const PullWaterDropHeader().style,
    waterDropMaterial => const PullWaterDropMaterialHeader().style,
    phoenix => const PullPhoenixHeader().style,
    taurus => const PullTaurusHeader().style,
    delivery => const PullDeliveryHeader().style,
  };
}

mixin _DemoAppearance on PullRefreshIndicator {
  AnimationController get controller;
  bool get disableAnimations;
  Color get color;
  IconData get arrow;
  String get title;
  @override
  Future<void> onStart(PullRefreshIndicatorState state) async {
    if (disableAnimations) {
      controller.value = 1;
      return;
    }
    await controller.forward(from: 0).orCancel;
  }

  @override
  Future<void> onEnd(PullRefreshIndicatorState state) async {
    if (disableAnimations) {
      controller.value = 0;
      return;
    }
    await controller.reverse(from: 1).orCancel;
  }

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) {
    final animate =
        state.phase == PullRefreshPhase.ready ||
        state.phase == PullRefreshPhase.processing ||
        state.phase == PullRefreshPhase.result ||
        state.phase == PullRefreshPhase.ending ||
        (state.phase == PullRefreshPhase.retracting &&
            state.result != PullRefreshResult.none);
    final Animation<double> animation = animate
        ? controller
        : const AlwaysStoppedAnimation(1);
    return ScaleTransition(
      scale: Tween<double>(begin: .85, end: 1).animate(animation),
      child: ColoredBox(
        color: color,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.phase == PullRefreshPhase.ready ||
                  state.phase == PullRefreshPhase.processing)
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(switch (state.result) {
                  PullRefreshResult.success => Icons.check_circle_outline,
                  PullRefreshResult.failure => Icons.error_outline,
                  PullRefreshResult.noMore => Icons.done_all,
                  _ => arrow,
                }),
              const SizedBox(width: 8),
              Text('自定义 $title · ${state.label}'),
              if (state.phase == PullRefreshPhase.drag ||
                  state.phase == PullRefreshPhase.armed)
                Text(' · ${(state.progress * 100).round()}%'),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoHeader extends PullRefreshHeader with _DemoAppearance {
  const _DemoHeader({
    required this.controller,
    required this.disableAnimations,
    required super.style,
    super.processingStyle,
    super.position,
    super.visibility,
  }) : super(completeDuration: const Duration(milliseconds: 400));
  @override
  final AnimationController controller;
  @override
  final bool disableAnimations;
  @override
  Color get color => Colors.blue.shade100;
  @override
  IconData get arrow => Icons.south;
  @override
  String get title => 'Header';
}

class _DemoFooter extends PullRefreshFooter with _DemoAppearance {
  const _DemoFooter({
    required this.controller,
    required this.disableAnimations,
    required super.style,
    super.processingStyle,
    super.position,
    super.visibility,
  }) : super(completeDuration: const Duration(milliseconds: 400));
  @override
  final AnimationController controller;
  @override
  final bool disableAnimations;
  @override
  Color get color => Colors.orange.shade100;
  @override
  IconData get arrow => Icons.north;
  @override
  String get title => 'Footer';
}
