# 默认指示器动画核对

核对日期：2026-12-25。范围包含默认卡片和十种内置外观，以及各自的 Header/Footer。
结论：**目前并非全部与参考原版一致**。Material、Cupertino 的主要视觉动画已有原生帧对照；
Bezier、BezierCircle、WaterDrop、WaterDropMaterial 及Phoenix、Taurus、Delivery 已补齐原版视觉阶段和绘制；Classic仍有原版切换效果及选项未移植。
不能把“能显示、能运行”当成动画一致。

## 核对基准

EasyRefresh 固定提交 `dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862`，
SmartRefresher 固定提交 `0be096c1a822fb03b38115cd76d1bee7e5afdaa2`。
Material、Cupertino 以本项目 `.fvm/flutter_sdk/packages/flutter/lib/src/` 中的
`material/refresh_indicator.dart`、`cupertino/refresh.dart` 为视觉基准。
本次不是对未固定版本的最新分支作保证。

比较拖动、达到阈值、松手归位、执行、结果、回落和取消阶段。
PullRefresh 保留自己的手势、阻尼、任务锁、三种运动方式及前景/后景布局；归一化进度相同的视觉帧一致，
不表示触发距离、占位 sliver 或滚动物理与原版相同。原版 Header 的视觉扩展为 Footer、
横向及其他布局，也属于本项目适配，不是上游已有的所有组合。

## 各外观结果

| 外观 | 参照 | 已对齐或保留 | 尚存差异 |
| --- | --- | --- | --- |
| 默认卡片 | 本项目实现 | 拉动进度圈、状态文字；ready→processing 保留同一进度组件 | 没有一一对应的上游原版，不能称为 Classic 的完整移植 |
| Classic | EasyRefresh Classic；SmartRefresher 文字状态 | 默认follow，200ms负半周翻转，执行进度圈，结果图标/文字 | 未移植 EasyRefresh 图标切换的淡入/缩放和时间消息；进度圈尺寸、停留时长不同。SmartRefresher 默认 releaseIcon 也并非同一种翻转 |
| Material | Flutter RefreshIndicator | 默认 fixed 的圆盘尺寸、位置/弧线/颜色、150ms 归位、200ms 取消与结果缩小；默认无结果停留 | 保留本项目触发距离；Footer、横向、其他布局及 noMore 图标是扩展；没有复制整套原生滚动控制 |
| Cupertino | Flutter CupertinoSliverRefreshControl | 默认follow，画布随实际拉动空间变化；半径14、边缘16、刻度揭开及前35%透明度曲线、armed转动、按回落空间缩小并在10%隐藏 | 原生 armed 即可启动回调，本项目松手后启动；占位机制、触发距离、取消回落物理不同；Footer/横向等是扩展 |
| Bezier | EasyRefresh Bezier | 已移植原版偏移曲线、距离/速度弹簧、七球300ms合并、32像素沙漏1200ms easeOut旋转、结果扩散裁剪；原版绘制像素对照通过 | 使用本项目手势、实际拉动空间和任务阶段；默认follow映射above前景层级，不复制上游sliver/控制器及额外选项 |
| BezierCircle | EasyRefresh BezierCircle | 已移植执行时300ms球体分离、波浪交点与球尾、进度环、500ms扩环渐隐及300ms落球；原版绘制像素对照通过 | 以连续800ms时钟衔接完成动画；修正原版落球末帧的退化几何和重绘条件；Footer/横向/反向为本项目扩展 |
| WaterDrop | SmartRefresher WaterDrop | 原版QqPainter几何、offset−44限制0至50；400×拉伸量/50 ms收缩及任务等待、水滴自身400ms渐隐、25像素平台进度圈、灰色结果图标/文字与600ms停留；原版绘制像素对照通过 | 默认unFollow、extent60；offset采用实际视觉距离，保留本项目触发距离/阻尼/回落；Footer、横向、noMore和中文状态为本项目扩展，不复制全部可配置项 |
| WaterDropMaterial | SmartRefresher WaterDropMaterial | 已移植三段曲线、拉动圆盘、offset40显现、550ms bounceOut牵引/归位及等待、300ms结果缩小；原版绘制像素对照通过 | 默认fixed对应Front，绘制区100、extent80；取消通过最后拉动距离与回落空间映射；Footer/横向/其他布局为扩展 |
| Phoenix | EasyRefresh Phoenix | 原版天空/建筑/太阳路径、原始坐标与比例、最大宽420、按距离缩放建筑和太阳、1000ms旋转；默认结果停留1000ms，done停止时钟；原版关键帧像素对照通过 | 用当前实际视觉距离和任务阶段；默认follow映射above前景，不复制原版滚动物理 |
| Taurus | EasyRefresh Taurus | 原版飞机/云层布局、最大宽420、三角摆动逐周期变号、1000ms周期及每周期随机风线、250ms飞机退场；结果期间完成当前运动周期后停止；原版关键帧像素对照通过 | 风线使用随机分布，测试为两侧注入同一随机种子；新一轮拉动立即清除旧风线与时钟，保留此前重启修复 |
| Delivery | EasyRefresh Delivery | 原版200像素气球、50像素包裹、200ms合并、1600ms运动、16像素漂浮、旋转原点、云速600/1600/900、500ms退场及云层渐隐；默认extent150、100ms结果停留、透明天空；原版关键帧像素对照通过 | 默认100ms停留后onEnd再等待500ms，让云层渐隐完成后回落；新一轮拉动立即恢复布局并重置云层，保留此前重启修复；内容回落仍采用本项目物理 |

“主要视觉已对齐”限于上述已验证的默认参数与阶段，不能理解为所有参数、平台和布局逐像素一致。
原版内部的渐隐/缩放属于外观自身行为；本项目公共布局仍不添加统一淡入淡出。
不同的默认结果停留时长也会改变整体节奏，不应只比较单个 AnimationController.duration。

## 本次修正

- Material 在结果结束后进入新一轮拉动时立即重置位置，避免恢复圆盘大小后从旧停留点退回边缘；取消仍保留200ms回收。
- Cupertino、WaterDropMaterial 在结果后重新拉动时清除上轮距离记录，避免重新显示旧刻度或圆盘；取消回收继续使用当轮距离。WaterDropMaterial 同时重建原生进度圈，消除旧圆弧残影，ready/processing 仍复用进度圈。
- Delivery 在拉动阶段直接更新气球和包裹位置，避免重新拉动时继续从执行位置补间回收；开始/结果阶段动画保留。
- Classic armed 箭头由正半周改为负半周，保留200ms往返动画。
- 默认卡片 ready→processing 使用相同进度组件身份，避免重新启动进度圈。
- 三种场景独立使用原版控制器与SVG坐标；SceneIndicatorView按核心phase衔接processed/done，无独立结果计时器。
- Phoenix结果停留1000ms，done停止旋转；Taurus结果停留250ms，保留原版退场轨迹。
- Delivery默认extent150、透明天空、100ms结果停留，onEnd再等待500ms完成云层渐隐。
- 各场景支持状态及MediaQuery的关闭动画设置，无更多数据且无可见空间时停止时钟；Header/Footer保持独立。

## 指定指示器的完整视觉移植

Bezier / BezierCircle 默认 `follow`：EasyRefresh 的默认 `above` 在已移动的内容前景绘制，
本项目使用前景跟随布局并将绘制区域沿实际拉动空间伸展，保留波浪与内容边缘的关系。
默认 extent 为100，用于执行停留和内部波浪/球体基准；不能仅用固定100像素画布模拟原版。
显式选择其他 PullRefreshStyle 时仍使用该布局的层级和位置规则。

Bezier 默认结果停留300ms，与背景扩散消失同步。BezierCircle 默认无额外停留，
结束钩子等待800ms完成动画再回落。WaterDropMaterial 默认fixed、extent80、绘制区100；
开始钩子等待550ms牵引归位，结束钩子等待300ms缩小，默认无额外结果停留。
自定义 onStart/onEnd 与 completeDuration 继续可用，会影响整体节奏。

没有替换本项目此前约定的Apple手势阻尼、原始触发距离和内容回落弹簧。
波浪自身使用原版距离/速度弹簧，并新增状态 velocity 接收实际视觉拉动速度。
因此“完整移植”指默认绘制与指示器自身动画阶段，不代表上游整个滚动控制系统被复制。
上游原始ball-drop退化几何与shouldRepaint错误已修正，不保留这些缺陷。

WaterDrop 默认unFollow、extent60，采用松手时视觉距离快照作为收缩起点，
避免内容归位改变正在收缩的水滴。原版animateTo按剩余控制器范围缩短等待，
例如视觉距离80对应拉伸36、收缩288ms；距离94及以上收缩400ms。
水滴自身渐隐始终400ms，收缩先结束时立即切换执行进度圈。
结果图标尺寸24、间隔15、灰色图标/文字，600ms后按布局回落，无独立结束渐隐。
关闭动画时跳过等待与持续转动；自定义生命周期钩子仍可延长节奏。

三种场景默认follow，绘制区沿实际视觉距离伸展。Phoenix默认extent100、结果停留1000ms；
Taurus默认extent100、结果停留250ms；Delivery默认extent150、结果停留100ms。
各自原版控制器维护运动，不再用统一正弦时钟近似场景。Sky颜色仍可配置；
Phoenix/Taurus默认蓝色，Delivery默认透明；不添加结果文字或通用渐隐。
Delivery的云层渐隐属于原版局部视觉效果，公共布局仍不增加透明度动画。
本项目在Delivery的onEnd等待500ms，保证done阶段的云层渐隐完成后再回落。
原版新一轮拖动可能继续保留云层位置或合并补间，本项目继续执行此前约定的立即重置。
不对上游整个滚动控制系统、手势阈值、阻尼或所有配置的逐帧等价作保证。

## 验证与边界

新增位置与运动样式分离（above/behind/custom）、公开Controller、两端触发配置、可选自动加载和安全区/物理参数。
保留原始手势、滚动链和指示器自身动画；Locator、Sliver占位及二楼暂缓。
`capabilities_test.dart`新增50项，覆盖实际绘制层级、Controller生命周期和监听重入、独立阈值/onEdge/达到即触发、
自动加载去重与数据增长/noMore/隐藏区域/横向反向RTL/同轴和异轴嵌套、安全区及弹簧逐帧限位。
包与示例静态分析无问题，该轮完整回归850项通过；未做真机验证。

导入整理仅限`packages/pull_refresh_plus`：通用组件使用`widgets.dart`，Material/Cupertino类型通过公开入口的`show`按需导入。
修正遗留图标名称，未改动动画逻辑；包与示例静态分析无问题，800项回归测试全部通过，未做真机验证。

`material_indicator_test.dart`、`cupertino_indicator_test.dart` 直接构建原生与当前外观，
比较相同归一化进度的关键帧。`builtin_indicator_test.dart` 检查 Classic 翻转中间帧，
`default_indicator_test.dart` 检查进度组件身份。`scene_indicator_test.dart` 构建固定版本原版场景与当前场景，
比较宽320/600、正向/反向的拖动、超阈值、合并、多个运动周期、processed和done关键帧像素；
另外检查默认参数、双端任务锁、结束钩子等待、关闭动画、无更多数据与销毁。
最近一次刷新库完整回归796项测试通过，覆盖布局切换、取消、横向、普通组件和 NestedScrollView，静态分析无问题。
新增自定义示例的noMore设置与重置选项后，39项示例回归通过，静态分析无问题；
新增四项交互测试检查各Footer可见性下不执行加载、重置后恢复加载，并保留窄屏布局检查。
新增 Controller、独立触发配置和自动加载示例，14项交互测试覆盖状态监听、任务锁、两端起点限制、
达到即触发、自动加载开关与距离、noMore恢复和窄屏布局；53项示例回归通过。
布局枚举更名为 IndicatorPosition 后，68项 capabilities 测试通过；其中覆盖三种布局层级与
四种运动方式的双端组合、实际像素层级和外部指示器生命周期，静态分析无问题。
随后移除 PullRefreshStyle.behind，后景层级、边缘位置限制和揭开裁剪由 IndicatorPosition.behind 控制；
移除运动样式的层级权重和后景布局类。更新示例的独立层级选择，并补充横向/反向、NestedScrollView
及 noMore 的前景/后景组合；853项完整回归通过，静态分析无问题，未做真机验证。
PullRefreshResult 新增 none，状态快照公开独立 result，默认/普通回落重置/显式 noMore 重置后为 none。
同步及异步 none 回调保留结束钩子和回落，不作为成功或清除 noMore；旧 void 回调继续成功。
新增默认状态、none 结果和 noMore 保留测试，并检查生命周期结果与重置；859项完整回归通过，静态分析无问题。
统一生命周期后删除 PullRefreshMode、state.mode 及场景专用 SceneIndicatorMode，
内置指示器、Controller、示例和测试统一读取 phase/result，Footer 加载锁由独立 noMore 表达。
取消手势直接进入 retracting，不执行开始或结束钩子；任务锁由 ready 至 ending 阶段推导。
结束动画在首次进入结果或结束阶段启动，避免零结果停留漏启动及后续阶段重复启动。
phase_state_test.dart 新增20项，覆盖双端四种结果、生命周期钩子和任务锁、none 重置、
静态/NestedScrollView/横向取消、noMore 手势与重置，以及仅执行时显示的取消/none任务区分。
示例另补双端连续操作测试，检查上一轮结束后取消拉动不会复用旧缩放动画。
本轮881项完整回归通过，包与示例静态分析无问题；未做真机验证。
随后简化内部实现：运动样式只保留几何、可见性和内容运动规则，由合成器共用 IndicatorViewport；
删除无重写的 shouldBuild 和未使用的触发距离参数，按稳定 Key 合成前后景层。
配置快照一次解析方向与两端安全区，展示计算和 Controller 发布分别复用局部快照；
保留活动 Session、同步生命周期通知和帧后状态发布，不新增跨帧配置缓存。
自动加载复用刚检查的滚动链及已记录的边界，手动加载仍重新读取观察到的位置。
库实现净减少55行；新增7项交互测试覆盖纵横向的配置更新与冻结、失败/noMore 后加载去重、
任务期间滚动组件替换和两端布局切换时的组件状态保留。
本轮888项完整回归通过，包与示例静态分析无问题；未做性能测量或真机验证。
再次核对简化后的嵌套与动画：未发现共享视口、配置复用或滚动链复用引入的功能回归。
Classic、Cupertino 的 Header/Footer 默认运动改为follow，Material/WaterDropMaterial 保持fixed，
WaterDrop 保持unFollow，波浪与三种场景保持follow；显式运动配置继续可用。
Cupertino 的follow画布改为实际拉动空间，保留16像素刻度边距，避免固定60像素画布造成进入位置偏移。
横向示例切换外观时使用该风格默认运动，手动选择的运动可在切换后覆盖。
nested_indicator_test.dart 新增50项，包含10项双端默认配置与40项实际嵌套交互；
覆盖十种风格、双端、静态/内层列表、内层手势归属、实际裁剪与固定头部、
取消、完整生命周期、内容归位、滚动组件身份保留和任务结束后再次拉动。
另补两项Cupertino拉动空间测试和一项横向示例默认运动选择测试，原生/移植关键帧与连续拉动像素测试继续通过。
本轮941项完整回归通过，包与示例静态分析无问题；未做真机视觉与手感验证。
新增architecture_test.dart的19项测试覆盖手势归属、嵌套刷新、排除区域、拒绝用户滚动的物理、
配置冻结、场景重新挂载、Nested overlap变化和回落期间语义重启。
result_test.dart的58项测试覆盖同步/异步success、failure、加载noMore、旧void回调兼容、
noMore持久化与刷新恢复、hasMore约束、结束动画失败、横向语义操作和销毁后结果隔离。
其中新增32项覆盖noMore来源、四种布局与四种可见性组合，检查手势位移、回落与不执行任务钩子；
另两项检查ListView和NestedScrollView在滚动链到达底部前不显示noMore，横向语义测试也检查锁定后的手势展示。

`ported_indicator_test.dart` 使用reference目录的固定提交原版绘制代码进行像素对照，
覆盖偏移/反向曲线、背景消失、球体交点、球尾、落球和三段水滴/牵引曲线；
另检查300/500/550/800/1200ms关键帧、默认布局、任务锁、关闭动画、取消和销毁。
这些测试不是所有风格和完整滚动流程的逐帧像素对照或真机视觉验收。
`water_drop_indicator_test.dart` 对照原版QqPainter五个拉伸帧，核对收缩与渐隐中间帧、
平台进度圈、结果排版、600ms任务锁、取消、关闭动画、销毁以及松手距离快照。
指定风格的原版视觉移植已完成；未在真机上对比手感、帧率与动画观感。

## 连续拉动检查

`indicator_restart_test.dart` 对默认卡片和十种内置风格分别检查成功、失败、noMore、取消后的再次拉动。
覆盖Header/Footer、纵向/反向和支持的横向组合；场景指示器保持仅纵向支持。
新一轮拖动的首帧与100ms后截图一致，并与全新创建的同状态指示器做像素对照，
检查旧位置、缩放、透明度、形变、进度圈和场景时钟是否残留。
Cupertino、WaterDropMaterial 还检查内容回落未结束时新一轮idle不恢复上轮视觉进度。
Material、Cupertino、WaterDropMaterial 的既有原生/参考关键帧与取消回收测试继续通过。
示例自定义缩放指示器在拉动阶段使用固定动画值，不继续消费上一轮生命周期控制器。
业务自定义builder由业务维护动画，本次未对任意外部实现作保证。

## 原版源码入口

- [EasyRefresh Classic](https://github.com/xuelongqy/flutter_easy_refresh/blob/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/classic/classic_indicator.dart)
- [EasyRefresh Bezier](https://github.com/xuelongqy/flutter_easy_refresh/tree/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/bezier)
- [EasyRefresh BezierCircle](https://github.com/xuelongqy/flutter_easy_refresh/tree/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/bezier_circle)
- [SmartRefresher WaterDrop](https://github.com/peng8350/flutter_pulltorefresh/blob/0be096c1a822fb03b38115cd76d1bee7e5afdaa2/lib/src/indicator/waterdrop_header.dart)
- [SmartRefresher Material / WaterDropMaterial](https://github.com/peng8350/flutter_pulltorefresh/blob/0be096c1a822fb03b38115cd76d1bee7e5afdaa2/lib/src/indicator/material_indicator.dart)
- [EasyRefresh Phoenix](https://github.com/xuelongqy/flutter_easy_refresh/tree/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/phoenix)
- [EasyRefresh Taurus](https://github.com/xuelongqy/flutter_easy_refresh/tree/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/taurus)
- [EasyRefresh Delivery](https://github.com/xuelongqy/flutter_easy_refresh/tree/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/delivery)
