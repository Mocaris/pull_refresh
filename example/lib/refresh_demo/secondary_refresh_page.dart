import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class SecondaryRefreshPage extends StatefulWidget {
  const SecondaryRefreshPage({super.key});

  @override
  State<SecondaryRefreshPage> createState() => _SecondaryRefreshPageState();
}

class _SecondaryRefreshPageState extends State<SecondaryRefreshPage> {
  final _controller = PullRefreshController();
  final _panelScroll = ScrollController();
  double _triggerDistance = 160;
  double _extent = 320;
  double _closeDistance = 70;
  bool _enableRefresh = true;
  int _refreshes = 0;
  int _loads = 0;

  @override
  void dispose() {
    _controller.dispose();
    _panelScroll.dispose();
    super.dispose();
  }

  Future<PullRefreshResult> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _refreshes++;
      _loads = 0;
    });
    return PullRefreshResult.success;
  }

  Future<PullRefreshResult> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() => _loads++);
    return _loads < 3 ? PullRefreshResult.success : PullRefreshResult.noMore;
  }

  Widget _picker(
    String label,
    double value,
    List<double> options,
    String Function(double) labelOf,
    ValueChanged<double> onChanged,
  ) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 240),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        Flexible(
          child: DropdownButton<double>(
            isExpanded: true,
            value: value,
            items: [
              for (final option in options)
                DropdownMenuItem(
                  value: option,
                  child: Text(
                    labelOf(option),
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

  Widget _buildSecondary(
    BuildContext context,
    PullRefreshSecondaryState state,
  ) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onPrimaryContainer;
    return ColoredBox(
      color: theme.colorScheme.primaryContainer,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (state.phase == PullRefreshSecondaryPhase.armed ||
              constraints.maxHeight < 150) {
            return Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '二楼页面 · ${state.phase.name}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: foreground,
                    ),
                  ),
                ),
              ),
            );
          }
          return Column(
            children: [
              SizedBox(
                key: const ValueKey('secondary-drag-handle'),
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(Icons.layers_outlined, color: foreground),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '二楼页面 · ${state.phase.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _controller.closeHeaderSecondary,
                        child: const Text('返回'),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: theme.colorScheme.surface,
                  child: ListView.builder(
                    controller: _panelScroll,
                    itemExtent: 48,
                    itemCount: 24,
                    itemBuilder: (_, index) => ListTile(
                      dense: true,
                      title: Text('二楼列表项 ${index + 1}'),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  '列表可独立滚动；顶部栏向上拖动超过 '
                  '${_closeDistance.toInt()} px 或点“返回”关闭',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: foreground),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('二楼')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _picker(
                      '二楼阈值：',
                      _triggerDistance,
                      const [120, 160, 200],
                      (value) => '${value.toInt()} px',
                      (value) => _triggerDistance = value,
                    ),
                    _picker(
                      '二楼高度：',
                      _extent,
                      const [0, 260, 320, 420],
                      (value) => value == 0 ? '视口' : '${value.toInt()} px',
                      (value) => _extent = value,
                    ),
                    _picker(
                      '关闭回缩：',
                      _closeDistance,
                      const [50, 70, 90],
                      (value) => '${value.toInt()} px',
                      (value) => _closeDistance = value,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _controller.openHeaderSecondary,
                      child: const Text('打开二楼'),
                    ),
                    OutlinedButton(
                      onPressed: _controller.closeHeaderSecondary,
                      child: const Text('关闭二楼'),
                    ),
                    FilterChip(
                      label: const Text('普通刷新回调'),
                      selected: _enableRefresh,
                      onSelected: (value) =>
                          setState(() => _enableRefresh = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('刷新次数：$_refreshes · 加载次数：$_loads'),
                const SizedBox(height: 8),
                const Text('下拉超过二楼阈值松手进入二楼；普通阈值到二楼阈值之间松手仍正常刷新。'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: PullRefresh(
              controller: _controller,
              onRefresh: _enableRefresh ? _refresh : null,
              onLoad: _load,
              header: const PullRefreshHeader(style: PullRefreshStyle.follow),
              footer: const PullRefreshFooter(style: PullRefreshStyle.follow),
              secondaryHeader: PullRefreshSecondary(
                triggerDistance: _triggerDistance,
                extent: _extent == 0 ? null : _extent,
                closeTriggerDistance: _closeDistance,
                builder: _buildSecondary,
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 280,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swipe_vertical,
                            size: 56,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '主页面内容',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '下拉刷新；继续下拉超过二楼阈值松手进入二楼。\n'
                            '加载三次后没有更多数据，刷新可重置。',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
