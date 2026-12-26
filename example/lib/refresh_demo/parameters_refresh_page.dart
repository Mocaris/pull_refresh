import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

enum _ContentKind { list, grid, single, static }

enum _LabelMode { standard, progress, hidden }

class ParametersRefreshPage extends StatefulWidget {
  const ParametersRefreshPage({super.key});

  @override
  State<ParametersRefreshPage> createState() => _ParametersRefreshPageState();
}

class _ParametersRefreshPageState extends State<ParametersRefreshPage> {
  final _controller = PullRefreshController();
  final _scroll = ScrollController();
  final _refreshSemantic = TextEditingController();
  final _loadSemantic = TextEditingController();

  int _mount = 0;
  int _items = 20;
  int _refreshes = 0;
  int _loads = 0;
  bool _allowChildScroll = false;
  bool _initialRefresh = false;
  bool _hasMore = true;
  bool _reverse = false;
  bool _enableRefresh = true;
  bool _enableLoad = true;
  bool _useConfiguration = false;
  bool _safeArea = true;
  Axis _axis = Axis.vertical;
  _ContentKind _content = _ContentKind.list;
  _LabelMode _labelMode = _LabelMode.standard;
  double _triggerDistance = 80;
  double? _autoLoadDistance;
  double _dragFactor = .45;
  double _maxOverOffset = 160;
  double? _headerMaxOver;
  double? _footerMaxOver;
  int _springPreset = 0;
  PullRefreshStyle _style = PullRefreshStyle.follow;
  PullRefreshStyle? _processingStyle;
  IndicatorPosition _position = IndicatorPosition.above;
  PullRefreshVisibility _visibility = PullRefreshVisibility.onDrag;
  double _extent = 56;
  Duration _completeDuration = Duration.zero;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    _refreshSemantic.dispose();
    _loadSemantic.dispose();
    super.dispose();
  }

  Future<PullRefreshResult> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _items = 20;
      _refreshes++;
      _loads = 0;
    });
    return PullRefreshResult.success;
  }

  Future<PullRefreshResult> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _items += 10;
      _loads++;
    });
    return _loads < 3 ? PullRefreshResult.success : PullRefreshResult.noMore;
  }

  PullRefreshCallback? get _refreshCallback => _enableRefresh ? _refresh : null;
  PullRefreshCallback? get _loadCallback => _enableLoad ? _load : null;

  PullRefreshPhysics _physics() => PullRefreshPhysics(
    dragFactor: _dragFactor,
    maxOverOffset: _maxOverOffset,
    headerMaxOverOffset: _headerMaxOver,
    footerMaxOverOffset: _footerMaxOver,
    spring: switch (_springPreset) {
      1 => const SpringDescription(mass: .5, stiffness: 100, damping: 16),
      2 => const SpringDescription(mass: 1, stiffness: 240, damping: 22),
      _ => null,
    },
  );

  PullRefreshLabelBuilder? get _labelBuilder => switch (_labelMode) {
    _LabelMode.standard => null,
    _LabelMode.progress =>
      (state) =>
          '${state.isHeader ? '刷新' : '加载'}·${state.phase.name}·'
          '${(state.progress * 100).round()}%',
    _LabelMode.hidden => (_) => '',
  };

  PullRefreshHeader _header() => PullClassicHeader(
    style: _style,
    processingStyle: _processingStyle,
    position: _position,
    visibility: _visibility,
    extent: _extent,
    completeDuration: _completeDuration,
    safeArea: _safeArea,
  );

  PullRefreshFooter _footer() => PullClassicFooter(
    style: _style,
    processingStyle: _processingStyle,
    position: _position,
    visibility: _visibility,
    extent: _extent,
    completeDuration: _completeDuration,
    safeArea: _safeArea,
  );

  Widget _item(BuildContext context, int index) => index == _items
      ? Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              _loads < 3 && _hasMore
                  ? '共 $_items 条，继续加载'
                  : _hasMore
                  ? '没有更多数据，下拉刷新可重置'
                  : 'hasMore = false',
              textAlign: TextAlign.center,
            ),
          ),
        )
      : ListTile(
          title: Text('第 ${index + 1} 条数据'),
          trailing: const Icon(Icons.drag_handle),
        );

  Widget _scrollable() {
    const physics = ClampingScrollPhysics();
    final key = PageStorageKey((_content, _axis));
    return switch (_content) {
      _ContentKind.list => ListView.builder(
        key: key,
        controller: _scroll,
        scrollDirection: _axis,
        reverse: _reverse,
        physics: physics,
        itemExtent: _axis == Axis.vertical ? 56 : 140,
        itemCount: _items + 1,
        itemBuilder: _item,
      ),
      _ContentKind.grid => GridView.builder(
        key: key,
        controller: _scroll,
        scrollDirection: _axis,
        reverse: _reverse,
        physics: physics,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _axis == Axis.vertical ? 2 : 1,
          mainAxisExtent: 72,
        ),
        itemCount: _items + 1,
        itemBuilder: _item,
      ),
      _ContentKind.single => SingleChildScrollView(
        key: key,
        controller: _scroll,
        scrollDirection: _axis,
        reverse: _reverse,
        physics: physics,
        child: _axis == Axis.vertical
            ? Column(
                children: [
                  for (var index = 0; index <= _items; index++)
                    SizedBox(height: 56, child: _item(context, index)),
                ],
              )
            : Row(
                children: [
                  for (var index = 0; index <= _items; index++)
                    SizedBox(width: 140, child: _item(context, index)),
                ],
              ),
      ),
      _ContentKind.static => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '普通不可滑动组件\n刷新 $_refreshes 次 · 加载 $_loads 次\n'
            '任务期间可滚动 child：$_allowChildScroll',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    };
  }

  Widget _dropdown<T>(
    String label,
    T value,
    List<(T, String)> options,
    ValueChanged<T> onChanged,
  ) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label：'),
        Flexible(
          child: DropdownButton<T>(
            isExpanded: true,
            value: value,
            items: [
              for (final (option, title) in options)
                DropdownMenuItem(
                  value: option,
                  child: Text(
                    title,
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

  Widget _optionalMaxPicker(
    String label,
    double? value,
    ValueChanged<double?> onChanged,
  ) => _dropdown<double>(label, value ?? 0, [
    (0, '跟随 maxOverOffset'),
    for (final option in [60.0, 120.0, 240.0]) (option, '${option.toInt()} px'),
  ], (option) => onChanged(option == 0 ? null : option));

  Widget _buildRefresh() => PullRefresh(
    key: ValueKey(_mount),
    controller: _controller,
    allowChildScrollWhileProcessing: _allowChildScroll,
    initialRefresh: _initialRefresh,
    autoLoadDistance: _autoLoadDistance,
    hasMore: _hasMore,
    scrollDirection: _axis,
    reverse: _reverse,
    triggerDistance: _triggerDistance,
    physics: _useConfiguration ? null : _physics(),
    header: _useConfiguration ? null : _header(),
    footer: _useConfiguration ? null : _footer(),
    labelBuilder: _useConfiguration ? null : _labelBuilder,
    refreshSemanticLabel: _refreshSemantic.text.trim().isEmpty
        ? null
        : _refreshSemantic.text.trim(),
    loadSemanticLabel: _loadSemantic.text.trim().isEmpty
        ? null
        : _loadSemantic.text.trim(),
    onRefresh: _refreshCallback,
    onLoad: _loadCallback,
    child: _scrollable(),
  );

  Widget _buildContent(BuildContext context) {
    final refresh = _buildRefresh();
    final content = _useConfiguration
        ? PullRefreshConfiguration(
            header: _header(),
            footer: _footer(),
            physics: _physics(),
            labelBuilder: _labelBuilder,
            child: refresh,
          )
        : refresh;
    return Column(
      children: [
        SizedBox(
          height: math.min(MediaQuery.sizeOf(context).height * .42, 300),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _dropdown<_ContentKind>('child', _content, const [
                      (_ContentKind.list, 'ListView'),
                      (_ContentKind.grid, 'GridView'),
                      (_ContentKind.single, 'SingleChildScrollView'),
                      (_ContentKind.static, '静态组件'),
                    ], (value) => _content = value),
                    _dropdown<Axis>('方向', _axis, const [
                      (Axis.vertical, '纵向'),
                      (Axis.horizontal, '横向'),
                    ], (value) => _axis = value),
                    _dropdown<double>('容器阈值', _triggerDistance, const [
                      (40.0, '40 px'),
                      (80.0, '80 px'),
                      (120.0, '120 px'),
                      (160.0, '160 px'),
                    ], (value) => _triggerDistance = value),
                    _dropdown<double>(
                      '自动加载',
                      _autoLoadDistance ?? -1,
                      const [
                        (-1.0, '关闭'),
                        (0.0, '0 px'),
                        (60.0, '60 px'),
                        (120.0, '120 px'),
                        (240.0, '240 px'),
                      ],
                      (value) => _autoLoadDistance = value < 0 ? null : value,
                    ),
                    _dropdown<double>('dragFactor', _dragFactor, const [
                      (.3, '0.3'),
                      (.45, '0.45'),
                      (.6, '0.6'),
                      (1.0, '1.0'),
                    ], (value) => _dragFactor = value),
                    _dropdown<double>(
                      'maxOverOffset',
                      _maxOverOffset,
                      const [
                        (60.0, '60 px'),
                        (160.0, '160 px'),
                        (240.0, '240 px'),
                      ],
                      (value) => _maxOverOffset = value,
                    ),
                    _optionalMaxPicker(
                      'Header 上限',
                      _headerMaxOver,
                      (value) => _headerMaxOver = value,
                    ),
                    _optionalMaxPicker(
                      'Footer 上限',
                      _footerMaxOver,
                      (value) => _footerMaxOver = value,
                    ),
                    _dropdown<int>('弹簧', _springPreset, const [
                      (0, '默认'),
                      (1, '柔和'),
                      (2, '偏硬'),
                    ], (value) => _springPreset = value),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _dropdown<PullRefreshStyle>('样式', _style, [
                      for (final style in PullRefreshStyle.values)
                        (style, style.name),
                    ], (value) => _style = value),
                    _dropdown<double>(
                      '执行时',
                      _processingStyle?.index.toDouble() ?? -1,
                      [
                        (-1.0, '沿用样式'),
                        for (final style in PullRefreshStyle.values)
                          (style.index.toDouble(), style.name),
                      ],
                      (value) => _processingStyle = value < 0
                          ? null
                          : PullRefreshStyle.values[value.toInt()],
                    ),
                    _dropdown<IndicatorPosition>('层级', _position, [
                      for (final position in [
                        IndicatorPosition.above,
                        IndicatorPosition.behind,
                        IndicatorPosition.custom,
                      ])
                        (position, position.name),
                    ], (value) => _position = value),
                    _dropdown<PullRefreshVisibility>('显示', _visibility, [
                      for (final visibility in PullRefreshVisibility.values)
                        (visibility, visibility.name),
                    ], (value) => _visibility = value),
                    _dropdown<double>('extent', _extent, const [
                      (56.0, '56 px'),
                      (80.0, '80 px'),
                      (120.0, '120 px'),
                    ], (value) => _extent = value),
                    _dropdown<Duration>('结果停留', _completeDuration, const [
                      (Duration.zero, '0 ms'),
                      (Duration(milliseconds: 300), '300 ms'),
                      (Duration(milliseconds: 600), '600 ms'),
                    ], (value) => _completeDuration = value),
                    _dropdown<_LabelMode>('标签', _labelMode, const [
                      (_LabelMode.standard, '默认'),
                      (_LabelMode.progress, '阶段+进度'),
                      (_LabelMode.hidden, '隐藏'),
                    ], (value) => _labelMode = value),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: const Text('允许任务期间滚动'),
                      selected: _allowChildScroll,
                      onSelected: (value) =>
                          setState(() => _allowChildScroll = value),
                    ),
                    FilterChip(
                      label: const Text('initialRefresh'),
                      selected: _initialRefresh,
                      onSelected: (value) =>
                          setState(() => _initialRefresh = value),
                    ),
                    FilterChip(
                      label: const Text('hasMore'),
                      selected: _hasMore,
                      onSelected: (value) => setState(() => _hasMore = value),
                    ),
                    FilterChip(
                      label: const Text('reverse'),
                      selected: _reverse,
                      onSelected: (value) => setState(() => _reverse = value),
                    ),
                    FilterChip(
                      label: const Text('onRefresh'),
                      selected: _enableRefresh,
                      onSelected: (value) =>
                          setState(() => _enableRefresh = value),
                    ),
                    FilterChip(
                      label: const Text('onLoad'),
                      selected: _enableLoad,
                      onSelected: (value) =>
                          setState(() => _enableLoad = value),
                    ),
                    FilterChip(
                      label: const Text('safeArea'),
                      selected: _safeArea,
                      onSelected: (value) => setState(() => _safeArea = value),
                    ),
                    FilterChip(
                      label: const Text('子树配置'),
                      selected: _useConfiguration,
                      onSelected: (value) =>
                          setState(() => _useConfiguration = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 180,
                      child: TextField(
                        controller: _refreshSemantic,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'refreshSemanticLabel',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: TextField(
                        controller: _loadSemantic,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'loadSemanticLabel',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        setState(() => _mount++);
                      },
                      child: const Text('重新挂载'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _loads = 0;
                          _hasMore = true;
                        });
                        _controller.resetNoMore();
                      },
                      child: const Text('重置 noMore'),
                    ),
                    OutlinedButton(
                      onPressed: _controller.callRefresh,
                      child: const Text('程序化刷新'),
                    ),
                    OutlinedButton(
                      onPressed: _controller.callLoad,
                      child: const Text('程序化加载'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '刷新次数：$_refreshes · 加载次数：$_loads · 数据条数：$_items\n'
                  'allowChildScrollWhileProcessing：$_allowChildScroll · '
                  'initialRefresh：$_initialRefresh · hasMore：$_hasMore',
                ),
                const Text('任务期间锁定 child 时，列表拖动和滚轮不会滚动，点击仍可用；完成回落后恢复。'),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: content),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('参数测试')),
    body: SafeArea(top: false, child: _buildContent(context)),
  );
}
