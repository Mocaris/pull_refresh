import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class HapticRefreshPage extends StatefulWidget {
  const HapticRefreshPage({super.key});

  @override
  State<HapticRefreshPage> createState() => _HapticRefreshPageState();
}

class _HapticRefreshPageState extends State<HapticRefreshPage> {
  PullRefreshHaptic _headerHaptic = PullRefreshHaptic.mediumImpact;
  PullRefreshHaptic _footerHaptic = PullRefreshHaptic.lightImpact;
  int _refreshes = 0;
  int _loads = 0;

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

  Widget _hapticPicker(
    String label,
    PullRefreshHaptic value,
    ValueChanged<PullRefreshHaptic> change,
  ) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 300),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        Flexible(
          child: DropdownButton<PullRefreshHaptic>(
            isExpanded: true,
            value: value,
            items: [
              for (final haptic in PullRefreshHaptic.values)
                DropdownMenuItem(
                  value: haptic,
                  child: Text(
                    haptic.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => change(value));
            },
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('震动反馈')),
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
                    _hapticPicker(
                      'Header 震动：',
                      _headerHaptic,
                      (value) => _headerHaptic = value,
                    ),
                    _hapticPicker(
                      'Footer 震动：',
                      _footerHaptic,
                      (value) => _footerHaptic = value,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('刷新次数：$_refreshes · 加载次数：$_loads'),
                const SizedBox(height: 8),
                const Text('下拉刷新或上拉加载达到阈值时按所选样式震动；程序化、初始刷新和自动加载不震动。'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: PullRefresh(
              onRefresh: _refresh,
              onLoad: _load,
              header: PullClassicHeader(
                style: PullRefreshStyle.follow,
                haptic: _headerHaptic,
              ),
              footer: PullClassicFooter(
                style: PullRefreshStyle.follow,
                haptic: _footerHaptic,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '普通不可滑动组件\n\n'
                    'Header 震动：${_headerHaptic.name}\n'
                    'Footer 震动：${_footerHaptic.name}\n'
                    '加载三次后没有更多数据，下拉刷新可重置。',
                    textAlign: TextAlign.center,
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
