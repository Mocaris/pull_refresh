part of 'pull_refresh.dart';

class _PullRefreshState extends State<PullRefresh>
    with TickerProviderStateMixin
    implements
        PullAutoLoadHost,
        PullRefreshDragHost,
        PullRefreshPresentationSource {
  PullRefreshLocalizations? _localizations;
  // Resolved idle configuration; invalidated when widget or inherited
  // dependencies change so active sessions can keep their frozen snapshot.
  PullRefreshSession? _cachedSession;
  // NestedScrollView overlap handle/leading edge cached across rebuilds.
  ({SliverOverlapAbsorberHandle? handle, bool leading})? _overlapTarget;
  double _viewportDimension = 0;
  // Mirrors MediaQuery.disableAnimations; refreshed in didChangeDependencies.
  bool _disableAnimationsValue = false;
  bool _secondaryWasActive = false;
  late final PullRefreshDragEngine _drag;
  late final PullSecondaryController _secondary;
  late final PullRefreshPresenter _presenter;
  late final PullRefreshControllerBridge _controllerBridge;
  late final _autoLoad = PullAutoLoadController(this);
  late final _contentProbe = PullContentEmptyProbe(
    onChanged: (_) {
      if (mounted) setState(() {});
    },
  );
  late final _overlap = PullOverlapWatcher(
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  @override
  void initState() {
    super.initState();
    _drag = PullRefreshDragEngine(
      host: this,
      vsync: this,
      secondary: () => _secondary,
    );
    _secondary = PullSecondaryController(
      vsync: this,
      configuration: () => _drag.configuration,
      viewportDimension: () => _viewportDimension,
      visualPullOffset: () => _drag.motion.visual.value,
      disableAnimations: () => _disableAnimations,
      onCancelNormalDrag: () => _drag.cancelDrag(),
    );
    _secondary.addListener(_onSecondaryChanged);
    _presenter = PullRefreshPresenter(this);
    _controllerBridge = PullRefreshControllerBridge(
      run: (header) => _drag.runTask(header),
      resetNoMore: _resetNoMore,
      openSecondary: _drag.openSecondary,
      closeSecondary: _drag.closeSecondary,
      snapshot: () => (
        header: _presenter.indicatorState(true),
        footer: _presenter.indicatorState(false),
      ),
    );
    _controllerBridge.bind(this, widget.controller);
    if (widget.initialRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.initialRefresh) _drag.runTask(true);
      });
    }
  }

  PullRefreshSession _snapshot() =>
      _cachedSession ??= resolvePullRefreshSession(
        context: context,
        header: widget.header,
        footer: widget.footer,
        inheritHeader: widget._inheritHeader,
        inheritFooter: widget._inheritFooter,
        inheritPhysics: widget._inheritPhysics,
        physics: widget.physics,
        onRefresh: widget.onRefresh,
        onLoad: widget.onLoad,
        defaultTriggerDistance: widget.triggerDistance,
        labelBuilder: widget.labelBuilder,
        secondaryHeader: widget.secondaryHeader,
        scrollDirection: widget.scrollDirection,
        reverse: widget.reverse,
        localizations: _localizations,
      );

  Axis get _axis => axisDirectionToAxis(_drag.configuration.axisDirection);
  bool get _disableAnimations => _disableAnimationsValue;

  // PullRefreshPresentationSource
  @override
  PullRefreshIndicatorNotifier get notifier => _drag.indicatorNotifier;
  @override
  PullRefreshSession get configuration => _drag.configuration;
  @override
  bool get pullingHeader => _drag.pullingHeader;
  @override
  double get distance => _drag.distance;
  @override
  double get releaseVelocity => _drag.releaseVelocity;
  @override
  double get releaseOffset => _drag.releaseOffset;
  @override
  double get viewportDimension => _viewportDimension;
  @override
  double get visualOffset => _drag.motion.visual.value;
  @override
  bool get contentEmpty => _contentProbe.empty;
  @override
  bool get secondaryActive => _secondary.active;
  @override
  PullRefreshStyle? get settlingStyle => _drag.settlingStyle;
  @override
  IndicatorGeometry indicatorGeometry(double offset, double extent) =>
      _drag.motion.indicatorGeometry(offset, extent);

  // Content probing is only needed when an edge uses contentEmpty visibility.
  bool get _needsContentProbe {
    final configuration = _drag.configuration;
    return configuration.header.visibility ==
            PullRefreshVisibility.contentEmpty ||
        configuration.footer.visibility == PullRefreshVisibility.contentEmpty;
  }

  // PullAutoLoadHost
  @override
  Axis get scrollDirection => widget.scrollDirection;
  @override
  double? get autoLoadDistance => widget.autoLoadDistance;
  @override
  Axis get scrollAxis => _axis;
  @override
  double get scrollAxisSign => _drag.axisSign;
  @override
  bool get busy => _drag.busy;
  @override
  bool get canLoad => _drag.canLoad;
  @override
  bool get motionVisible => _drag.motion.visible;
  @override
  bool ownsScrollContext(BuildContext scrollContext) =>
      _ownsScrollContext(scrollContext);
  @override
  bool isOffstage(BuildContext context) => isOffstageContext(context);
  @override
  void setAutoLoadChain(PullScrollChain chain) => _drag.adoptChain(chain);
  @override
  void runAutoLoadTask() => _drag.runTask(false, fromAutoLoad: true);

  // PullRefreshDragHost
  @override
  bool get hasRefreshCallback => widget.onRefresh != null;
  @override
  bool get hasLoadCallback => widget.onLoad != null;
  @override
  bool get hasMore => widget.hasMore;
  @override
  PullRefreshController? get controller => widget.controller;
  @override
  bool get disableAnimations => _disableAnimations;
  @override
  PullRefreshSession resolveSession() => _snapshot();
  @override
  PullRefreshIndicatorState indicatorState(bool isHeader) =>
      _presenter.indicatorState(isHeader);
  @override
  PullRefreshStyle styleFor(bool isHeader, PullRefreshIndicator indicator) =>
      _presenter.style(isHeader, indicator);
  @override
  bool alwaysShown(PullRefreshIndicator indicator) =>
      _presenter.alwaysShown(indicator);
  @override
  bool deferToDescendant(Widget widget, Axis axis) =>
      widget is PullRefresh && widget.scrollDirection == axis;
  @override
  void onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void onIndicatorChanged() {
    if (!mounted) return;
    setState(() {});
    // Publish every lifecycle transition, including synchronous task results.
    _controllerBridge.publishNow();
  }

  @override
  void resetAutoLoad() => _autoLoad.reset();
  @override
  void rescheduleAutoLoad() => _autoLoad.reschedule();
  @override
  void consumeManualAutoLoad(Axis axis) => _autoLoad.consumeManual(axis);

  void _scheduleContentProbe() => _contentProbe.schedule(
    context: () => context,
    axis: () => _axis,
    isOffstage: isOffstageContext,
    enabled: () => _needsContentProbe,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _localizations = PullRefreshLocalizations.maybeOf(context);
    _disableAnimationsValue =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _cachedSession = null;
    _overlapTarget = null;
    _scheduleContentProbe();
  }

  @override
  void didUpdateWidget(PullRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cachedSession = null;
    if (oldWidget.scrollDirection != widget.scrollDirection ||
        oldWidget.reverse != widget.reverse) {
      _overlapTarget = null;
    }
    if (oldWidget.child != widget.child ||
        oldWidget.header != widget.header ||
        oldWidget.footer != widget.footer ||
        oldWidget.scrollDirection != widget.scrollDirection ||
        oldWidget.reverse != widget.reverse) {
      _scheduleContentProbe();
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.unbind(this);
      _controllerBridge.bind(this, widget.controller);
    }
    if (oldWidget.autoLoadDistance != widget.autoLoadDistance) {
      _autoLoad.reset();
      _autoLoad.reschedule();
    }
    if (!oldWidget.hasMore && widget.hasMore) {
      _autoLoad.reset();
      _drag.indicatorNotifier.resetNoMore();
    }
  }

  void _resetNoMore() {
    _autoLoad.reset();
    _drag.indicatorNotifier.resetNoMore();
    if (mounted) setState(() {});
  }

  bool _onScroll(ScrollNotification notification) {
    _autoLoad.handleScroll(notification.context, notification.metrics.axis);
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.metrics.axis == widget.scrollDirection) {
      _scheduleContentProbe();
    }
    _autoLoad.handleScroll(notification.context, notification.metrics.axis);
    return false;
  }

  bool _ownsScrollContext(BuildContext scrollContext) {
    _PullRefreshState? owner;
    scrollContext.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is _PullRefreshState) {
        final state = element.state as _PullRefreshState;
        if (state.widget.scrollDirection == widget.scrollDirection) {
          owner = state;
          return false;
        }
      }
      return true;
    });
    return identical(owner, this);
  }

  void _onSecondaryChanged() {
    final active = _secondary.active;
    if (active == _secondaryWasActive) return;
    _secondaryWasActive = active;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controllerBridge.unbind(this);
    _overlap.dispose();
    _secondary.removeListener(_onSecondaryChanged);
    _drag.dispose();
    _secondary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Resolve the active frozen session or the cached idle one.
    final defaults = PullRefreshConfiguration.maybeOf(context);
    final configuration = _drag.configuration;
    final spring = configuration.physics.spring;
    assert(
      spring == null ||
          (spring.mass.isFinite &&
              spring.mass > 0 &&
              spring.stiffness.isFinite &&
              spring.stiffness > 0 &&
              spring.damping.isFinite &&
              spring.damping > 0),
    );
    assert(!configuration.header.completeDuration.isNegative);
    assert(!configuration.footer.completeDuration.isNegative);
    final overlap = _overlapTarget ??= _drag.chain.nestedOverlap(
      context,
      _axis,
    );
    _overlap.watch(overlap.handle);
    final l10n = configuration.localizations ?? PullRefreshLocalizations.zh;
    return PopScope<void>(
      canPop: !_secondary.active,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !_secondary.active) return;
        unawaited(_drag.closeSecondary());
      },
      child: Semantics(
        customSemanticsActions: {
          if (!_drag.busy && widget.onRefresh != null)
            CustomSemanticsAction(
              label:
                  widget.refreshSemanticLabel ??
                  defaults?.refreshSemanticLabel ??
                  l10n.refreshSemanticLabel,
            ): () =>
                _drag.runTask(true),
          if (!_drag.busy && widget.onLoad != null && _drag.canLoad)
            CustomSemanticsAction(
              label:
                  widget.loadSemanticLabel ??
                  defaults?.loadSemanticLabel ??
                  l10n.loadSemanticLabel,
            ): () =>
                _drag.runTask(false),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _drag.onPointerDown,
          onPointerMove: _drag.onPointerMove,
          onPointerUp: _drag.onPointerUp,
          onPointerCancel: _drag.onPointerCancel,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onMetrics,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final dimension = _axis == Axis.vertical
                      ? constraints.maxHeight
                      : constraints.maxWidth;
                  _viewportDimension = dimension.isFinite ? dimension : 0;
                  return AnimatedBuilder(
                    animation: Listenable.merge([
                      _drag.motion.visual,
                      _drag.motion.content,
                      _drag.motion.presentation,
                      // Listen to scroll positions only while pull/retraction
                      // calculations depend on native overscroll.
                      if (_drag.distance > 0 ||
                          _drag.busy ||
                          _drag.motion.visible)
                        ..._drag.chain.positions,
                      _secondary,
                    ]),
                    builder: (context, _) {
                      _controllerBridge.schedulePublish();
                      final configuration = _drag.configuration;
                      final forward =
                          configuration.axisDirection == AxisDirection.down ||
                          configuration.axisDirection == AxisDirection.right;
                      // Native bounce is compensated once in the layout so the
                      // visual offset is not doubled.
                      final nativeOverscroll = _drag.chain.overscroll(
                        _drag.pullingHeader == forward,
                      );
                      final inset = overlap.handle?.layoutExtent ?? 0.0;
                      final layout = PullRefreshLayout(
                        header: _presenter.presentation(true, nativeOverscroll),
                        footer: _presenter.presentation(
                          false,
                          nativeOverscroll,
                        ),
                        leadingOverlap: math.max(
                          overlap.leading ? inset : 0,
                          forward
                              ? configuration.headerSafeOffset
                              : configuration.footerSafeOffset,
                        ),
                        trailingOverlap: math.max(
                          overlap.leading ? 0 : inset,
                          forward
                              ? configuration.footerSafeOffset
                              : configuration.headerSafeOffset,
                        ),
                        pullDown: _drag.pullingHeader,
                        axisDirection: configuration.axisDirection,
                        contentOffset: _drag.motion.content.value,
                        nativeOverscroll: nativeOverscroll,
                        child: PullChildScrollLock(
                          // A live pull owns the child until release; the task
                          // lock can optionally cover the whole lifecycle.
                          blocking:
                              _drag.pullGestureActive ||
                              (!widget.allowChildScrollWhileProcessing &&
                                  _drag.pullOrTaskActive),
                          child: widget.child,
                        ),
                      );
                      final secondary = configuration.secondaryHeader;
                      if (secondary == null) {
                        if (_secondary.hasResidualState) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted ||
                                _drag.configuration.secondaryHeader != null) {
                              return;
                            }
                            _secondary.discard();
                          });
                        }
                        return layout;
                      }
                      if (!_secondary.active) return layout;
                      final secondaryState = _secondary.stateFor(
                        secondary,
                        axisDirection: configuration.axisDirection,
                        viewportDimension: _viewportDimension,
                      );
                      return Stack(
                        fit: StackFit.passthrough,
                        children: [
                          IgnorePointer(
                            child: ExcludeFocus(
                              excluding: true,
                              child: ExcludeSemantics(
                                excluding: true,
                                child: layout,
                              ),
                            ),
                          ),
                          if (secondaryState.offset > 0 &&
                              secondaryState.extent > 0)
                            buildPullSecondaryPanel(
                              secondary: secondary,
                              state: secondaryState,
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
