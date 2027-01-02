// Panel transparency variant C: ultraThin, frost alpha 0.70, tint wallpaper 0 / no-wallpaper 0 (baseline 1.28.1 tint 0.02/0.12 frost 1.0)
// 1.28.0 (Jonny 2026-12-31 内测): 面板背景
// 回磨砂 (玻璃核心看不清, 已移除渲染),
// ultraThin + tint 比 1.27.0 续16 再透一点。
// 1.27.0 续6 (Jonny 2026-12-31): 去掉手动
// 「解除占用」按钮 (自动解除够用); 模块自动
// 签名增强 (证书判定/触发/扫描兜底, 见
// LCSetGoAutoSign); 面板掉帧优化 (壁纸预模糊
// 替代全屏玻璃实时模糊, displaylink 只在位移
// 时更新) + 底部通底无圆角 (背景延伸至屏底,
// 顶部保持圆角)。
// LCSetGo 1.27.0 — StikJIT 合并进 Set (Jonny
// 2026-12-31 批准): 独立插件 LCStikJIT 0.1.0
// 多任务真机调通后并入。面板系统组整行:
// 左「StikJIT」开关 (默认关) + 右「导入配对
// 文件」按钮 (文件选择器, 自动复制改名为
// Documents/LCStikJIT/pairingFile.plist)。
// 开 = 拦截 stikjit:// 带 pid 链接 (多任务),
// ZCJIT/StikJIT 引擎载荷首次开启时在线下载
// (1.28.0 瘦身, 不再内嵌), 签名后宿主进程
// attach, 失败回退原链接
// 交 StikDebug; 关 = 不装钩子/不预热, 链接
// 原样放行; 经典无 pid 链接始终放行。宿主
// UI 进程 only (global/guest 不跑)。含 1.26.1
// global 自愈 (未单独发布, 本版取代)。
// 1.27.0 续 (Jonny 2026-12-31): StikJIT 开关
// 自动控制 LC 设置-JIT 工具: 开 = 保存原
// LCJITEnablerType 后设为 1 (StikDebug, 拦截
// 前提), 关 = 还原原值; 启动时开关已开则
// 重申 =1 (原值记录保留), 关则不动。
// 1.27.0 续2 (Jonny 真机反馈 2026-12-31):
// StikJIT 开关与其它开关列对齐 (左半列卡片);
// 多客体占用修复: 会话按 pid 跟踪去重, 每
// intercept 独立线程 + 20s 看门狗超时回退原
// 链接, 失败重试一次, 过期/已回退会话不再
// 迟到 attach, observer 用完移除。
// 1.27.0 续3 (Jonny 2026-12-31): 导入按钮
// 左侧常显配对状态: 有配对文件绿「已导入」,
// 无则红「未导入」, 字号略小于按钮 (面板
// 打开/导入后刷新)。
// LCSetGo 1.26.1 — global 自愈同步 (Jonny): 宿主
// 启动时若 Tweaks/global 副本已存在、且与
// UIAddOns 副本内容不一致 (FNV hash 记录比对,
// 签名会改字节故不直接比两文件), 自动用
// UIAddOns 覆盖同步 global (复用 install 复制+
// 签名)。global 不存在不新建, 开关语义不变;
// 闪退救援只覆盖 UIAddOns 一份, 重启后 global
// 自己跟上。fail-closed, 日志 global heal。
// LCSetGo 1.26.0 — 「共N个 App」计数标签 (网格
// footer LCAppGridLabel) 壁纸模式同 App 名称显示
// 逻辑: 白字+加强阴影 (alpha 0.65+layer radius2,
// 深浅同); 非壁纸恢复原生 secondaryLabel 无阴影。
// 运行时遍历 footer supplementary, 找不到
// fail-closed (Jonny 装测通过)。
// LCSetGo 1.25.0 — 壁纸深色调暗 25% (黑色遮罩,
// App 页+面板同步, 仅壁纸模式); 面板「自动图标
// 颜色」开关默认开, 跟随系统深浅写宿主
// darkModeIcon, 图标自动深浅变体; 面板原生液态
// 玻璃 + 自绘壁纸背景按屏幕全尺寸对齐 (透壁纸,
// 拖动不重影, 半拉全拉同透度); 面板分组 (窗口/
// 桌面/系统) 双列无框行, 原生开关; 改名多任务
// 控制按钮 / 单任务控制按钮, 单任务改开关
// (开=安装/关=卸载); 「屏幕悬浮按钮」开关默认
// 关, ZC HomeButton 搬运, 点击回 LC 桌面, 长按
// 退出所有应用, 双击预留; 壁纸模式 App 名称固定
// 白字+加强阴影, 版本号白字稍淡 (Jonny 装测通过)。
// LCSetGo 1.24.2 — 修复构建后重发两处 UI 改动
// (齿轮菜单「默认壁纸」、隐藏按钮红色), Jonny
// 真机装测确认不闪退。教训: 1.24.0 本地构建
// 社区 SDK libswiftUIKit.tbd 为空壳 + dynamic_lookup
// 掩盖缺失 + availability 桩误报系统版本, 产物
// 缺依赖/flat 绑定, 真机闪退并紧急回滚 1.24.1。
// 本地构建须用 build-support/ 的 os_version_check.c
// 与 custom tbd, 产物与上一稳定版逐项对齐依赖与
// 符号绑定, 真机装测通过才可发布。
// LCSetGo 1.24.1 — 紧急回滚：1.24.0 本地构建缺 libswiftUIKit 依赖真机闪退，发布包回退 1.23.0 代码（版本串改 1.24.1 过防旧校验）；源码保留两处 UI 改动，修构建后重发。
// LCSetGo 1.24.0 — 文案与颜色微调 (Jonny):
// 齿轮长按菜单「恢复默认壁纸」改名为「默认壁纸」;
// 隐藏App右侧「隐藏」按钮文字由蓝色改红色。
// 均为 Set 自有 UI, 不动 constructor 与耦合逻辑。
//
// LCSetGo 1.23.0 — 隐藏按钮 (Jonny: 在隐藏App
// 右侧加个「隐藏」，随隐藏App出现，点击「隐藏」
// 等同于连点5下空白处). Upstream hidden section
// header is section 1's LCAppGridLabel supplementary
// (configure header:true, interaction disabled);
// we add a 「隐藏」 button at its trailing side,
// shown only while unlocked, tap = relock() (the
// same write the 5-tap path does). Button touches
// are excluded from the blank-tap counter so a
// re-hide never seeds the next unlock count.
//
// LCSetGo 1.21.0 — 模块自动签名 (Jonny: 面板加
// 「模块自动签名」默认开): launch/foreground
// recursive scan of Tweaks + app-group Tweaks,
// invalid .dylib/.framework batch-signed via
// LCUtils.signFilesWithURLs, restart prompt.
// No certificate = skip (JIT mode needs none).
//
// LCSetGo 1.20.1 — 多任务标识改名多任务角标
// LCSetGo 1.20.0 — 修复文件导入 + 多任务模式
// master switches. 多任务模式 (Jonny: 开启后
// LC 设置-多任务前 6 项默认打开): batch-write
// the six upstream keys true — standard defaults
// LCLaunchInMultitaskMode /
// LCLaunchMultitaskMaximized, app-group suite
// LCMaxOneAppOnStage / LCAutoEndPiP /
// LCSkipTerminatedScreen /
// LCRestartTerminatedApp (LCMultitaskSettingView
// AppStorage domains verbatim) — recording
// originals first; off restores them. Throttled
// enforce on the tick while on.
//
// 修复文件导入 master switch
// (Jonny: 面板加个开关，开始后所有app默认开启
// 这个选项). Upstream per-app 修复文件导入 is
// LCAppInfo.fixFilePickerNew, stored as key
// "fixFilePickerNew" in each app's
// LCAppInfo.plist (bundle dir), default NO when
// absent; the guest reads that file at launch
// (LCBootstrap guestAppInfo -> TweakLoader
// DocumentPicker). Master on: batch-write true
// into every installed app's LCAppInfo.plist
// (Documents/Applications + app-group shared),
// recording each app's original value first;
// throttled enforce on the tick covers new
// installs and host in-memory saves overwriting
// the file. Master off: restore the recorded
// originals and clear the record (apps with no
// record are left untouched). A getter/setter
// hook on LCAppInfo (own methods, fail-closed)
// keeps the per-app settings page showing on
// while the master is on. Unparseable/missing
// LCAppInfo.plist = skipped, never created.
//
// LCSetGo 1.19.1 — version flicker, round 2
// (Jonny device 1.19.0: 显示隐藏app时，版本号
// 还是会闪一下). Root: unlock flip makes the
// host reloadData (animateChanges is false when
// unlocked changes, LCAppListView.update), so
// every cell is re-dequeued; prepareForReuse
// (ours, 1.19.0) clears the version text, and
// the earliest burst redecorate is 0.05s later
// — at least one rendered frame with no version,
// then it pops back = the flash. Fix: decorate
// synchronously inside the cell's OWN
// layoutSubviews (upstream overrides it; hook
// subclass-only like prepareForReuse). Order on
// reload: dequeue -> prepareForReuse -> host
// configure (name/icon set, setNeedsLayout) ->
// layoutSubviews (host sets icon/name frames,
// then we set version/dot) -> first render.
// Version is present in the first frame, no
// blank frame, no pop-in. Tick/burst stay as
// backstop. Layout path reads the cached
// version map only (no Info.plist scan inside
// layout); the 0.7s tick keeps the cache fresh.
//
//// LCSetGo 1.19.0 — 5-tap hidden toggle +
// version-label flicker fix (Jonny device video:
// 都改成5下吧，感觉3下隐私性不高；显示/隐藏时
// 版本号刷新重影). Blank AND footer now need 5
// taps both ways: our counter goes 3 -> 5 and the
// stock footer recognizer (numberOfTapsRequired
// = 3 upstream, the only tap recognizer on
// LCAppGridLabel) is raised to 5 every tick, else
// footer unlock would still fire at 3. Stock
// unlockHiddenApps guards already-unlocked and
// its recognizer was added before ours, so at
// tap 5 unlocked it no-ops, then we re-hide.
// Flicker root: host display() batch-updates /
// reloads on show/hide; reused cells kept our
// version label with the PREVIOUS app's text
// until the next 0.7s tick (ghost overlap), and
// the tick re-set text/frame/isHidden +
// bringSubviewToFront unconditionally, redrawing
// during the host animation. Fix: hook the
// cell's own prepareForReuse to clear/hide our
// label+dot, mutate only on change, dedupe
// tagged subviews, disable layer actions while
// decorating, and burst-decorate right after an
// unlock-state flip so new cells get versions
// immediately instead of up to 0.7s later.
//
// LCSetGo 1.18.3 — fix self-update download path
// (Jonny device 1.18.1 updating to 1.18.2 failed:
// addon.log api 403, github download stale).
// Root cause: the dylib URLs pointed at
// LCSetGo/LCSetGo.dylib, which still held the
// 1.18.1 build, while publishes land at the repo
// root LCSetGo.dylib (1.18.2). The stale guard
// rightly refused the old package, and its only
// retry was the rate-limited API (403). URLs now
// point at the root file; the download tries
// api/github/raw in turn until one serves the
// target version. 1.18.3 is published to both
// paths so 1.18.1 clients can still climb up.
//
// LCSetGo 1.18.2 — fix hidden-apps toggle
// (Jonny device 1.18.1: 页脚三连点显示正常，
// 空白不生效隐藏，页脚三连点也不生效隐藏，
// 应该是没找对接口). He was right: the symbol-
// table route's accessors don't exist in the
// shipped host binary (WMO internalizes
// SharedModel/DataManager; verified on the
// 3.8.16 nightly framework), so isUnlocked was
// always nil and no recognizer ever attached.
// New route (macOS-verified mimic): Mirror
// appListVC.sharedModel, Mirror read of the
// Published storage, write via runtime ivar
// offsets into PublishedSubject.currentValue
// after objectWillChange.send(); blank unlock
// via the stock footer onTripleTap closure.
// Recognizers now attach unconditionally and
// log the interface diagnostic once.
//
// LCSetGo 1.18.1 — hidden apps toggle (Jonny:
// 空白处连点3下，锁定显示、已显示隐藏):
// blank-area triple-tap unlocks when locked
// (FaceID, upstream authenticateUser equivalent)
// and re-hides when unlocked; footer triple-tap
// unlock stays stock.
// Upstream: footer label (LCAppGridLabel) triple-
// tap -> unlockHiddenApps() -> FaceID ->
// SharedModel.isHiddenAppUnlocked = true; nothing
// ever sets it back, only a restart (fresh model,
// default false). SharedModel is Swift-only, so
// flip it via the host symbol table, the route
// SourceBox already proved for apps/hiddenApps:
// DataManager.shared.model + the Bool accessors
// (…19isHiddenAppUnlockedSbvg/Sbvs, suffix pinned
// so the @Published projected value can't match).
// @Published setter publishes, host update() sees
// unlocked flip and refreshes the grid itself.
// Our tap counter only counts taps made while
// ALREADY unlocked (locked taps reset it), so the
// unlock sequence can never re-hide right after
// FaceID. Any miss fails closed: no recognizer,
// stock behavior, log says why. Same version:
// 已安装/卸载 capsules pinned to a real UISwitch's
// intrinsicContentSize (iOS 27 switch is bigger
// than the classic 51x31 hardcode).
//
// LCSetGo 1.17.1 — 已安装/卸载 capsules same
// size as a UISwitch (Jonny: 应该跟开关大小
// 一样): each capsule pinned to the switch's
// intrinsic 51x31, equal width/height, aligned
// with the switches in the other cards.
//
// LCSetGo 1.17.0 — panel switches for the grid
// decorations (Jonny: 在面板里，加上两个开关吧。
// 多任务标识、软件版本): 多任务标识 controls the
// running green dot, 软件版本 the version under
// the name; both default ON (unset key = on, so
// 1.16.x users keep the always-on look). Panel
// grid grows to six cards (3 rows), same card
// style. The 0.7s tick re-asserts visibility, so
// flipping a switch off hides existing dots /
// version labels on the next tick.
//
// LCSetGo 1.16.1 — running dot bigger + tucked
// in (Jonny: 有一点点小、偏左上悬空): diameter
// 12 -> 18 (1.5x), center pressed onto the icon's
// top-left rounded corner instead of floating
// outside it.
//
// LCSetGo 1.16.0 — running dot + version on the
// App grid (Jonny, no switches, always on): a
// green dot with white border at the icon's TOP-
// LEFT (Jonny corrected left, not right) while
// the app runs in multitask, and the current
// version in small gray text under the name.
// Upstream cell (LCAppIconCell) is Swift-only and
// configure() is not ObjC, and SharedModel is not
// NSObject, so no model hook/KVC: the 0.7s tick
// decorates visible cells matched by name label.
// Running names come from the quick-dock add/
// remove hooks (add carries displayName, remove
// only the dataUUID — map uuid -> name). Versions
// are scanned from Documents/Applications and
// app-group LiveContainer/Applications Info.plists
// with LCAppInfo's own keys (CFBundleDisplayName/
// Name/Executable, CFBundleShortVersionString/
// CFBundleVersion); duplicate names with differing
// versions are ambiguous and skipped. Any miss
// fails closed: no dot / no version, LC stock.
//
// LCSetGo 1.15.1 — panel cards compact + icons
// (Jonny: 第四卡标题汇成一行、卡片都再调小点;
// 标题前加图标，用 D 极简细线风的线框图标):
// fourth card title back to one line
// 窗口控制按钮（单窗口） (label shrinks to fit),
// cards tightened — padding 14 -> 10, title-
// control spacing 12 -> 8, title 16 -> 14pt,
// grid/stack spacing 12 -> 10, corner 16 -> 14.
// Each title gets a line-style SF Symbol before
// it (D preview semantics, no filled tile):
// 隐藏窗口栏 rectangle.topthird.inset.filled,
// 隐藏快捷栏 sidebar.right, 窗口控制按钮
// macwindow, 窗口控制按钮（单窗口） rectangle.
//
// LCSetGo 1.15.0 — minimize restore + gray dots
// (Jonny): (1) Yellow-minimized virtual window
// could not be restored from the App grid. Root
// cause was ours: 1.10.2 suppressed addRunningApp
// while 隐藏快捷栏 was on, but upstream restore
// (bringMultitaskViewToFront -> findMultitaskView)
// looks the window up in the dock manager's apps
// list, NOT by scanning windows as 1.10.2 assumed
// — suppressed app = empty list = tap finds
// nothing. Now the add always reaches the host
// (list intact, stock restore/minimize-all), and
// only the dock's hosting view is suppressed:
// found in the key window right after the host's
// two-hop async show, animations removed, alpha
// 0 + hidden instantly (not hideDock's 0.3s fade,
// which was the visible flash), re-asserted on
// the 0.7s tick. Switch off restores the view.
// Identification failure fails closed: dock stays
// visible, restore still works, log says why.
// (2) Single-window (classic guest) and native
// window yellow/green are gray + disabled (Jonny:
// 单窗口没法最小化和切换窗口); red unchanged,
// virtual windows keep full color.
//
// LCSetGo 1.14.1 — update-check cache busting
// (Jonny: 面板 1.13.0、服务器 1.14.0 仍报已最新):
// every check/download request now carries a
// millisecond timestamp query + Cache-Control /
// Pragma no-cache on both the API-first route and
// the raw fallback, over an ephemeral session with
// no local cache, so neither the raw CDN's 5-minute
// cache nor a local/proxy cache can hand back the
// previous version.json or dylib. Panel fourth
// card retitled 窗口控制按钮 / （单窗口） two lines
// (Jonny).
//
// LCSetGo 1.14.0 — yellow/green like ZC (Jonny:
// 改成一样): red close, yellow minimize, green
// maximize/restore. Upstream proof: the window
// bar's own three buttons call closeWindow /
// minimizeWindow / maximizeWindow on
// DecoratedAppSceneViewController (all ObjC
// methods; maximize toggles isMaximized), so a
// virtual window's yellow/green call the host's
// originals, same as red already did. Native
// windows and classic guests have no window to
// minimize/maximize (native = own full-screen
// scene, no host minimize entry, hiding its
// window would strand it — dock restore scans
// virtual views only; classic = guest took over
// the host process, cannot stay alive behind the
// host UI, and red already returns to LC), so
// yellow/green stay placeholders there — tapping
// only restarts the 5s. Fail closed throughout:
// selector missing = log + no action.
//
// LCSetGo 1.13.0 — panel four adjustments (Jonny):
//   1. Auto update check never popped: the 6-hour
//      throttle swallowed every same-evening
//      release (first successful check set the
//      timestamp, later launches all skipped).
//      Now it checks once per launch, re-arms on
//      foreground return after 10 minutes, and
//      logs why a found update is not presented.
//   2. Opening the panel always runs an update
//      check (no throttle): newer = button becomes
//      更新到 x.x.x (tap installs), else 已是最新.
//   3. The four options' note lines are removed;
//      no notes from now on (Jonny).
//   4. Four options in a two-column grid of rounded
//      cards: name on top, switch below; the
//      非多任务 card carries the 安装 / 已安装 /
//      卸载 capsules below its name.
//
// LCSetGo 1.12.1 — scroll hide/show removed
// (Jonny: 齿轮进左上胶囊后用不到了). The old
// top-right capsule is only the fail-closed
// fallback now and stays put on the App page;
// no scroll observation, no alpha fading.
//
// LCSetGo 1.12.0 — gear moves into the top-left
// capsule, replacing 「？」 (Jonny). Upstream proof:
// the capsule is not a SwiftUI toolbar —
// LCAppListViewController.updateToolbar() sets
// navigationItem.leftBarButtonItems = [+ menu,
// questionmark] (SideStore icon instead of ? when
// SideStore exists; that one is a customView).
// updateToolbar rebuilds the items on every
// refresh (viewWillAppear, installing, editing),
// so a one-time swap would be overwritten. Set
// hooks the VC's own viewWillAppear:/setEditing:
// animated: and re-swaps right after the original
// runs, with the 0.7s tick as backstop. The swap
// is positional (last left item, no customView,
// no menu — per upstream that is always the ?);
// a customView last item means SideStore sits
// there and Set fails closed to the old top-right
// capsule gear. Editing mode (left items nil)
// keeps the capsule hidden; the gear returns
// with the toolbar. In-bar gear no longer fades
// on scroll — nav bar items stay put.
//
// LCSetGo 1.11.0 — panel three adjustments (Jonny):
//   1. Auto update check on launch / entering the
//      App page, throttled to once per 6 hours
//      (last-check time in standard defaults); a
//      newer version pops an update alert (version
//      + notes + 安装更新 / 稍后), no update = silent.
//   2. Tapping 检查更新 installs directly when a
//      newer version exists (button carries state);
//      no newer version = 已是最新.
//   3. 隐藏LC快捷栏Dock renamed 隐藏快捷栏 and
//      moved to second place: 隐藏窗口栏 /
//      隐藏快捷栏 / 窗口控制按钮 /
//      窗口控制按钮（非多任务）.
//
// LCSetGo 1.10.2 — 隐藏LC快捷栏Dock flash killed
// (Jonny: 快捷栏 OK 80%，会闪一下再消失，不想
// 看到). Upstream show sequence: addRunningApp ->
// main.async { append; showDock() } -> showDock's
// own main.async { alpha 0; animate alpha -> 1 }.
// Any hide re-asserted from the add hook lands
// after that animation starts, so the dock always
// flashed. Now, while the switch is on, the add
// hook does not call the original at all: the app
// never enters the host's dock list, showDock is
// never triggered, nothing to flash. Suppressed
// adds are remembered (name/uuid/weak view) and
// replayed through the original add when the
// switch flips off, then showDock is driven as
// before. bringMultitaskViewToFront scans windows,
// not the dock list, so suppressed apps still
// come to front from the App grid.
//
// LCSetGo 1.10.1 — two device bugs (Jonny):
//   1. Classic-guest lights never reappeared on a
//      clock tap: the guest side had NO status-bar
//      tap hook at all (only didBecomeActive). The
//      host route (LCStatusBarManager) cannot exist
//      in a classic guest — LiveContainerSwiftUI is
//      dlopened only in the host-UI branch of
//      LCBootstrap, so the guest's status bar manager
//      is stock UIStatusBarManager. Guest side now
//      hooks its handleTapAction: (leading half
//      reveals + consumes, rest passes to original).
//   2. 隐藏LC快捷栏Dock did nothing: the manager
//      class lookup used the bare name
//      "MultitaskDockManager", but a Swift @objc
//      class's runtime name is module-qualified
//      ("LiveContainerSwiftUI.MultitaskDockManager")
//      — same miss as the 1.2.0/1.5.0 device log
//      ("manager class not found"). Lookup now tries
//      the qualified name first. The two older sweep
//      sites with the same bare lookup now use the
//      manager captured by the add/remove hooks
//      instead of performing `shared` (creating it
//      early force-unwraps the key window).
//
// LCSetGo 1.10.0 — 隐藏LC快捷栏Dock reopened
// (Jonny), new route: hook the two MultitaskDock-
// Manager entry points the host itself calls from
// ObjC (addRunningApp:appUUID:view: /
// removeRunningApp:), capture the manager from
// those calls, and drive the host's own original
// hideDock/showDock. No runtime class enumeration,
// no perform on the manager, no Mirror (1.6.0
// crash). Internal Swift calls to showDock bypass
// the ObjC IMP, so hiding is re-asserted after
// every add. LC's native 隐藏折叠Dock key is not
// touched (Jonny: native behavior, no interference).
//
// LCSetGo 1.9.3 — panel wording (Jonny): product
// copy always writes the full name 窗口控制按钮
// (红绿灯 is only how we talk about it); both notes
// reworded accordingly.
//
// LCSetGo 1.9.2 — panel detail (Jonny): the global
// row is titled 窗口控制按钮（非多任务） and its
// 安装 / 已安装 / 卸载 actions are capsules matching
// 检查更新 (blue / green / red).
//
// LCSetGo 1.9.1 — 非多任务客体加载修复: the
// constructor's host check (livecontainer scheme /
// bundle-ID prefix) always failed inside a classic
// guest, whose main bundle is the guest's, so the
// Tweaks/global copy stayed inactive and guest.log
// never existed in host Documents (guest HOME is
// the guest container). Global copy now proceeds
// past the constructor gate (Swift re-checks
// guestAppId, fail-closed) and guest logs go to
// the app-group container, visible from the host.
//
// LCSetGo 1.9.0 — 非多任务红绿灯 (Jonny: 试试):
// same dylib also installed to Tweaks/global so
// TweakLoader loads it inside classic guests (ZC
// floating-button route); panel installs/uninstalls
// the global copy, self-update syncs both copies.
// Guest side fail-closed: guestAppId + not
// LiveProcess + shared switch, else return.
//
// LCSetGo 1.8.4 — LiveContainer UIAddOn plugin.
//
// 1.8.4: non-multitask (classic single-guest) mode
// never showed the lights: device log shows the
// constructor re-running per app with only the host
// scene (scenes=1, no native candidate) — classic
// mode relaunches the LC process as the guest and
// UIAddOns are only loaded into the host UI process
// (LCBootstrap), never into the guest. A UIAddOn
// cannot reach a classic guest window. This build
// logs process/mode diagnostics and, if the dylib
// is ever loaded inside a guest process (global
// tweak folder), attaches the lights to that
// process's own key window, fail-closed.
// 1.8.3: fix 1.8.2 crash loop — AppSceneViewController
// does not override viewDidAppear:, so the 1.8.2 hook
// replaced UIViewController's method globally; every
// VC that appeared was treated as a native guest and
// place() crashed on isMaximized KVC. Now the hook is
// added to the subclass only (class_addMethod, parent
// untouched) and every entry re-checks the class.
// 1.8.2: fix 1.8.1 regression — isNativeWindow's
// suffix match also matched DecoratedAppSceneView-
// Controller (it ends in AppSceneViewController), so
// virtual guests took the native red path and
// terminate was not found. Native guests are now
// also registered directly from a viewDidAppear
// hook on AppSceneViewController instead of relying
// on scan discovery alone.
// 1.8.1: traffic capsule glass drops isInteractive
// (interactive glass carries a fill tint; zContainer's
// original does not set it) and uses capsule corner
// configuration, matching zContainer.
// 1.8.0: traffic lights unbind from 隐藏窗口栏 and
// get their own 窗口控制按钮 switch (Jonny: on =
// every window carries them, virtual + native).
// 1.6.1 removed both Dock features and fixed the
// 1.6.0 crash loop.
//
// Scope (Jonny, step by step, nothing extra):
//   1. A settings gear in the top-left capsule of
//      LC's App page (1.12.0), replacing 「？」; the
//      old top-right capsule is fail-closed
//      fallback only.
//   2. Tapping it opens a panel: version, one update
//      button right of the version (all states on the
//      button, notes in the restart alert), online
//      self-update.
//   3. 隐藏窗口栏 (1.1.0) + 窗口控制按钮 (1.4.0,
//      own switch since 1.8.0): hide the multitask window bar
//      on every guest window, key LCHideWindowBar,
//      copying upstream's updateVerticalConstraints
//      body with only the hide condition changed.
//      With its switch on, zContainer's top-left
//      traffic lights show on any guest window
//      (virtual or native) open/front, hide after
//      5s, clock tap reveals; red closes,
//      yellow/green placeholders (Jonny: 待定）.
//   4. 隐藏LC快捷栏Dock (1.10.0, Jonny reopened):
//      own switch, host's own hideDock/showDock
//      driven from add/remove hooks.
//
// Safety (DockGo lessons): the capsule stays a plain subview,
// never hooked. The one hook (1.1.0) replaces
// a single host method whose body is copied verbatim from
// upstream; class/method/property lookups are all runtime
// checked and fail closed to the original implementation.
import UIKit
import SwiftUI
import Combine
import LocalAuthentication
import PhotosUI
import UniformTypeIdentifiers
import CryptoKit
import Compression

enum LCSetGoInfo {
    static let version = "1.30.0"
    static let buildDate = "2027-01-01"
    // 1.0.4: update check/download go through the GitHub API
    // contents endpoint first — raw.githubusercontent.com sits
    // behind a 5-minute CDN cache that ignores query strings,
    // so a fresh publish stayed invisible for minutes even
    // with the 1.0.2 timestamp bust. The API has no such cache
    // (unauthenticated limit 60/hr/IP is plenty for a manual
    // check); raw remains as fallback if the API fails.
    static let apiVersionJSONURL = URL(string:
        "https://api.github.com/repos/Jonny-Zhou/LCTweaks/contents/LCSetGo/version.json")!
    // 1.18.3: the dylib lives at the repo root
    // (LCSetGo.dylib), not under LCSetGo/ — the
    // subfolder copy went stale at 1.18.1 and
    // broke the 1.18.1 -> 1.18.2 update.
    static let apiDylibURL = URL(string:
        "https://api.github.com/repos/Jonny-Zhou/LCTweaks/contents/LCSetGo.dylib")!
    static let versionJSONURL = URL(string:
        "https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCSetGo/version.json")!
    static let dylibURL = URL(string:
        "https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCSetGo.dylib")!
    // 1.14.1: github.com raw redirect is a different
    // CDN cache key than raw/.../main/... and is not
    // fetched in normal use, so it serves fresh when
    // the API is rate-limited (403) and the raw main
    // key is still inside its 5-minute cache.
    static let githubVersionJSONURL = URL(string:
        "https://github.com/Jonny-Zhou/LCTweaks/raw/refs/heads/main/LCSetGo/version.json")!
    static let githubDylibURL = URL(string:
        "https://github.com/Jonny-Zhou/LCTweaks/raw/refs/heads/main/LCSetGo.dylib")!
}

func lcSetGoLog(_ message: String) {
    let fm = FileManager.default
    guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let dir = docs.appending(path: "LCSetGo", directoryHint: .isDirectory)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let line = "\(Date()) \(message)\n"
    let url = dir.appending(path: "addon.log")
    if let handle = try? FileHandle(forWritingTo: url) {
        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        try? handle.close()
    } else {
        try? line.write(to: url, atomically: true, encoding: .utf8)
    }
}

/// Guest-process log: separate file + prefix, never
/// pollutes the host addon.log. 1.9.1: app-group
/// container, because a classic guest's Documents
/// are the guest container's — host Documents never
/// saw guest.log.
func lcSetGoGuestLog(_ message: String) {
    let fm = FileManager.default
    var base: URL?
    if let cls = NSClassFromString("LCSharedUtils") as? NSObject.Type,
       cls.responds(to: Selector(("appGroupID"))),
       let gid = cls.perform(Selector(("appGroupID")))?
           .takeUnretainedValue() as? String {
        base = fm.containerURL(
            forSecurityApplicationGroupIdentifier: gid)
    }
    guard let docs = base
        ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first
    else { return }
    let dir = docs.appending(path: "LCSetGo", directoryHint: .isDirectory)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let line = "\(Date()) guest \(message)\n"
    let url = dir.appending(path: "guest.log")
    if let handle = try? FileHandle(forWritingTo: url) {
        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        try? handle.close()
    } else {
        try? line.write(to: url, atomically: true, encoding: .utf8)
    }
}

@_cdecl("LCSetGoStart")
public func lcSetGoStart(_ pathPtr: UnsafePointer<CChar>?) {
    let ownPath = pathPtr.map { String(cString: $0) } ?? ""
    DispatchQueue.main.async {
        // ZC floating-button signal: lcGuestAppId set =
        // guest process (classic takes over the host
        // process, multitask runs in a LiveProcess).
        let guestAppId = LCSetGoGuestLights.guestAppId()
        let liveProcess = LCSetGoGuestLights.isLiveProcess()
        let hostUI = NSClassFromString("DecoratedAppSceneViewController") != nil
            || NSClassFromString("LCUITweakHelper") != nil
        let isGlobalCopy = ownPath.contains("/Tweaks/global/")
        lcSetGoLog("process pid=\(ProcessInfo.processInfo.processIdentifier) name=\(ProcessInfo.processInfo.processName) hostUI=\(hostUI) guestAppId=\(guestAppId ?? "nil") liveProcess=\(liveProcess) globalCopy=\(isGlobalCopy) multitaskMode=\(LCSetGoTrafficLights.multitaskModeForLog()) launchInMultitask=\(UserDefaults.standard.bool(forKey: "LCLaunchInMultitaskMode"))")
        if let guestAppId, !guestAppId.isEmpty {
            // 1.28.17 (Jonny): 应用保活, guest-side
            // silent-audio keepalive, switch default
            // off; installs its toggle observer even
            // when off so flipping the panel switch
            // reaches running guests.
            LCSetGoKeepAlive.startGuest()
            // Guest process. Multitask guests are covered
            // by the host-side lights; classic guests get
            // the in-process lights (global copy only).
            if liveProcess {
                // 1.28.14: host lights/button cover the
                // visuals, but guest touches never reach
                // the host's sendEvent (remote layer
                // host), so the 5s-hidden floating
                // button never woke inside guest apps.
                // ZC draws the button in the guest
                // process (TweakLoader) and hides the
                // host one; Set keeps the host button
                // (tap/double/long actions unchanged)
                // and the guest only forwards the touch
                // wake, ZC's sendEvent watch in-process.
                LCSetGoFloatingButton.startGuestWake()
                return
            }
            LCSetGoFloatingButton.startGuest()
            LCSetGoGuestLights.start()
            return
        }
        // Host UI process. The global copy is also loaded
        // here by TweakLoader; it must stay inactive or
        // everything would run twice.
        if isGlobalCopy {
            lcSetGoLog("global copy in host process, inactive")
            return
        }
        if hostUI {
            LCSetGoGlobalCopy.healIfNeeded()
            LCSetGoCapsuleController.shared.start()
            // 1.27.0: StikJIT host-UI only; switch
            // off = no hook, no prewarm.
            LCSetGoStikJIT.shared.startIfEnabled()
        } else {
            LCSetGoGuestLights.start()
        }
    }
}

/// Classic-mode guest process: no host, no window
/// shell. Attach the lights to this process's own
/// key window; red exits the guest process (the
/// classic-mode close), yellow/green placeholders.
/// Dormant unless injected into the guest.
final class LCSetGoGuestLights {
    private static var capsule: LCSetGoTrafficCapsule?
    private static var generation = 0
    private static var timer: Timer?

    static func guestAppId() -> String? {
        let sel = Selector(("lcGuestAppId"))
        guard UserDefaults.responds(to: sel) else { return nil }
        return UserDefaults.perform(sel)?.takeUnretainedValue() as? String
    }

    static func isLiveProcess() -> Bool {
        let sel = Selector(("isLiveProcess"))
        guard UserDefaults.responds(to: sel),
              let method = class_getClassMethod(UserDefaults.self, sel)
        else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(method_getImplementation(method), to: Fn.self)(
            UserDefaults.self, sel)
    }

    private static var started = false

    static func start() {
        guard !started else { return }
        started = true
        // Fail closed (ZC route): switch off = nothing
        // installed, no timer, no hooks, no KVC.
        guard LCSetGoTrafficLights.enabled else {
            lcSetGoGuestLog("lights start skipped, switch off")
            return
        }
        lcSetGoGuestLog("lights start enabled=true")
        installStatusBarTapHook()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { _ in reveal() }
        timer = Timer.scheduledTimer(withTimeInterval: 0.7,
                                     repeats: true) { _ in tick() }
        tick()
    }

    /// Clock tap reveals (1.10.1). A classic guest has
    /// no LCStatusBarManager — LiveContainerSwiftUI is
    /// dlopened only in LCBootstrap's host-UI branch —
    /// so the scene's status bar manager is the stock
    /// private UIStatusBarManager and its
    /// handleTapAction: is the tap entry (the method
    /// LC's subclass overrides in the host). Hook it
    /// in the guest process only: leading (clock) half
    /// reveals and consumes, the other half (or switch
    /// off) goes to the original so the guest still
    /// scrolls to top. Fail closed if class/method is
    /// missing. Class-level, so it applies whenever
    /// the scene creates its manager.
    private static var tapHookInstalled = false

    private static func installStatusBarTapHook() {
        guard !tapHookInstalled else { return }
        let sel = Selector(("handleTapAction:"))
        guard let cls = NSClassFromString("UIStatusBarManager"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoGuestLog("lights status bar tap hook skipped: UIStatusBarManager/handleTapAction: not found")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c) (NSObject, Selector, UIAction) -> Void
        let block: @convention(block) (NSObject, UIAction) -> Void = { obj, action in
            if LCSetGoTrafficLights.enabled {
                // xPosition is private; without it, any
                // tap reveals (ZC's fallback).
                var leading = true
                var xText = "?"
                if action.responds(to: Selector(("xPosition"))),
                   let x = action.value(forKey: "xPosition") as? NSNumber,
                   let width = keyWindow()?.bounds.width {
                    xText = "\(x.doubleValue)/\(width)"
                    leading = x.doubleValue < Double(width) / 2
                }
                lcSetGoGuestLog("lights status bar tap x=\(xText) leading=\(leading)")
                if leading {
                    reveal()
                    return
                }
            }
            unsafeBitCast(original, to: Fn.self)(obj, sel, action)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        tapHookInstalled = true
        lcSetGoGuestLog("lights status bar tap hook installed on UIStatusBarManager")
    }
    private static func keyWindow() -> UIWindow? {
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene else { continue }
            if let key = ws.windows.first(where: { $0.isKeyWindow }) {
                return key
            }
            if let first = ws.windows.first { return first }
        }
        return nil
    }

    private static var leaving = false

    /// Red in a classic guest = back to LC, ZC's
    /// goBack rhythm: clear the selected app, tell the
    /// guest it backgrounds (so it saves), 0.3s save
    /// window, then relaunch the host UI. exit(0) only
    /// if the host relaunch route is missing.
    static func leaveToHost() {
        guard !leaving else { return }
        leaving = true
        lcSetGoGuestLog("lights red leave to host")
        capsule?.isHidden = true
        capsule?.alpha = 0
        let sel = Selector(("lcUserDefaults"))
        if UserDefaults.responds(to: sel),
           let defaults = UserDefaults.perform(sel)?
               .takeUnretainedValue() as? UserDefaults {
            defaults.removeObject(forKey: "selected")
            defaults.removeObject(forKey: "selectedContainer")
            defaults.synchronize()
        }
        // Departure announcements, ZC LCAppDeparture
        // order: scene delegate + notification, then app.
        let app = UIApplication.shared
        let center = NotificationCenter.default
        let scenes = app.connectedScenes.filter {
            $0.activationState == .foregroundActive
                || $0.activationState == .foregroundInactive
        }
        func announce(_ sceneSel: Selector, _ sceneNote: Notification.Name,
                      _ appSel: Selector, _ appNote: Notification.Name) {
            for scene in scenes {
                if let delegate = scene.delegate as? NSObject,
                   delegate.responds(to: sceneSel) {
                    _ = delegate.perform(sceneSel, with: scene)
                }
                center.post(name: sceneNote, object: scene)
            }
            if !scenes.contains(where: { $0.delegate != nil }),
               let delegate = app.delegate as? NSObject,
               delegate.responds(to: appSel) {
                _ = delegate.perform(appSel, with: app)
            }
            center.post(name: appNote, object: app)
        }
        announce(Selector(("sceneWillResignActive:")),
                 UIScene.willDeactivateNotification,
                 Selector(("applicationWillResignActive:")),
                 UIApplication.willResignActiveNotification)
        announce(Selector(("sceneDidEnterBackground:")),
                 UIScene.didEnterBackgroundNotification,
                 Selector(("applicationDidEnterBackground:")),
                 UIApplication.didEnterBackgroundNotification)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let launchSel = Selector(("launchToGuestAppWithClassicMode:"))
            if let utils = NSClassFromString("LCSharedUtils") as? NSObject.Type,
               utils.responds(to: launchSel),
               let method = class_getClassMethod(utils, launchSel) {
                typealias Fn = @convention(c) (AnyObject, Selector, Bool) -> Void
                unsafeBitCast(method_getImplementation(method), to: Fn.self)(
                    utils, launchSel, false)
                lcSetGoGuestLog("lights host relaunch requested")
                // Host launch ends this process; if still
                // here in 3s it failed, come back.
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    leaving = false
                    lcSetGoGuestLog("lights host relaunch did not land, back")
                    reveal()
                }
            } else {
                lcSetGoGuestLog("lights host relaunch route missing, exit")
                exit(0)
            }
        }
    }

    private static func tick() {
        guard LCSetGoTrafficLights.enabled,
              let window = keyWindow() else {
            capsule?.isHidden = true
            return
        }
        if capsule == nil || capsule?.superview !== window {
            capsule?.removeFromSuperview()
            let c = LCSetGoTrafficCapsule(
                frame: CGRect(origin: .zero,
                              size: LCSetGoTrafficLights.metrics.size),
                grayYellowGreen: true)
            c.isHidden = true
            c.alpha = 0
            c.onDot = { index in
                if index == 0 {
                    leaveToHost()
                } else {
                    // Classic guest: no window to
                    // minimize/maximize (1.14.0) — the
                    // guest took over the host process,
                    // so it cannot stay alive behind
                    // the host UI; red already returns
                    // to LC. Placeholder: restart 5s.
                    lcSetGoGuestLog("lights dot=\(index) classic placeholder, no action")
                    reveal()
                }
            }
            window.addSubview(c)
            capsule = c
            lcSetGoGuestLog("lights attached window=\(window.bounds.size)")
            reveal()
        }
        if let capsule {
            let m = LCSetGoTrafficLights.metrics
            let status = window.windowScene?.statusBarManager?
                .statusBarFrame.height ?? 0
            capsule.frame = CGRect(
                x: window.safeAreaInsets.left + m.origin.x,
                y: max(status - 2, 0) + m.origin.y,
                width: m.size.width, height: m.size.height)
            window.bringSubviewToFront(capsule)
        }
    }

    private static func reveal() {
        tick()
        guard LCSetGoTrafficLights.enabled, let capsule else { return }
        generation += 1
        let gen = generation
        capsule.isHidden = false
        UIView.animate(withDuration: 0.2) { capsule.alpha = 1 }
        lcSetGoGuestLog("lights reveal")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            guard generation == gen else { return }
            UIView.animate(withDuration: 0.3, animations: {
                capsule.alpha = 0
            }, completion: { _ in
                if generation == gen, capsule.alpha == 0 {
                    capsule.isHidden = true
                }
            })
        }
    }
}

// MARK: - App-grid decoration switches (1.17.0)
//
// 多任务标识 (running green dot) + 软件版本
// (version under the name). Standard defaults,
// default ON: an unset key reads as on, matching
// the 1.16.x always-on behavior.
enum LCSetGoGridDecor {
    static let dotDefaultsKey = "LCSetGoRunningDot"
    static let versionDefaultsKey = "LCSetGoAppVersion"

    static var dotEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: dotDefaultsKey) == nil
            || defaults.bool(forKey: dotDefaultsKey)
    }

    static let autoIconDefaultsKey = "LCSetGoAutoIconColor"

    static var autoIconEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: autoIconDefaultsKey) == nil
            || defaults.bool(forKey: autoIconDefaultsKey)
    }

    static var versionEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: versionDefaultsKey) == nil
            || defaults.bool(forKey: versionDefaultsKey)
    }
}

// MARK: - 修复文件导入 master switch (1.20.0)
//
// Per-app storage (upstream LCAppInfo.m):
// _info dict in <bundle>/LCAppInfo.plist, key
// "fixFilePickerNew", absent = NO. Guest launch
// reads the file (LCBootstrap), so batch-writing
// the file is the canonical route; the host's
// in-memory LCAppInfo can later save a stale
// _info over our write, hence the throttled
// enforce while the master is on, plus a
// getter/setter hook so the per-app settings
// page agrees. Off restores recorded originals.
enum LCSetGoFixFileImport {
    static let defaultsKey = "LCSetGoFixFileImportAll"
    private static let originalsKey =
        "LCSetGoFixFileImportOriginals"
    private static let infoKey = "fixFilePickerNew"

    static var enabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var hookInstalled = false
    private static var lastEnforceAt = Date.distantPast

    static func install() {
        installHooks()
        if enabled { applyAll(force: true) }
    }

    /// Panel flip: persist, then apply/restore now.
    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        lcSetGoLog("fix file import switch=\(on)")
        if on {
            applyAll(force: true)
        } else {
            restoreAll()
        }
    }

    /// Tick backstop (throttled): new installs and
    /// host stale saves get re-written while on.
    static func enforceIfEnabled() {
        guard enabled,
              Date().timeIntervalSince(lastEnforceAt) > 15
        else { return }
        applyAll(force: false)
    }

    // MARK: Batch write / restore

    /// (identity, LCAppInfo.plist URL) per app.
    private static func appInfoFiles()
        -> [(String, URL)] {
        let fm = FileManager.default
        var roots: [(String, URL)] = []
        if let docs = fm.urls(
            for: .documentDirectory,
            in: .userDomainMask).first {
            roots.append(("docs", docs.appending(
                path: "Applications")))
        }
        if let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
           cls.responds(to: Selector(("appGroupID"))),
           let gid = cls.perform(Selector(("appGroupID")))?
               .takeUnretainedValue() as? String,
           let group = fm.containerURL(
               forSecurityApplicationGroupIdentifier: gid) {
            roots.append(("group", group.appending(
                path: "LiveContainer/Applications")))
        }
        var files: [(String, URL)] = []
        for (tag, root) in roots {
            guard let dirs = try? fm.contentsOfDirectory(
                atPath: root.path) else { continue }
            for dir in dirs where dir.hasSuffix(".app") {
                files.append(("\(tag)/\(dir)", root
                    .appending(path: dir)
                    .appending(path: "LCAppInfo.plist")))
            }
        }
        return files
    }

    /// Read-modify-write one LCAppInfo.plist.
    /// Returns the previous value, or nil when the
    /// file is missing/unparseable/write failed
    /// (fail closed: never create the file).
    @discardableResult
    private static func writeValue(
        _ value: Bool, to url: URL
    ) -> Bool? {
        guard let dict = NSDictionary(
                contentsOf: url) as? [String: Any]
        else { return nil }
        let previous =
            (dict[infoKey] as? NSNumber)?.boolValue ?? false
        if previous == value,
           dict[infoKey] != nil {
            return previous
        }
        var updated = dict
        updated[infoKey] = value
        guard let data = try? PropertyListSerialization
                .data(fromPropertyList: updated,
                      format: .binary, options: 0),
              (try? data.write(to: url,
                               options: .atomic)) != nil
        else { return nil }
        return previous
    }

    private static func applyAll(force: Bool) {
        lastEnforceAt = Date()
        var originals = UserDefaults.standard
            .dictionary(forKey: originalsKey)
            as? [String: Bool] ?? [:]
        var applied = 0, already = 0, skipped = 0
        for (identity, url) in appInfoFiles() {
            guard let dict = NSDictionary(
                    contentsOf: url) as? [String: Any]
            else { skipped += 1; continue }
            let current =
                (dict[infoKey] as? NSNumber)?.boolValue
                ?? false
            if originals[identity] == nil {
                originals[identity] = current
            }
            if current {
                already += 1
            } else if writeValue(true, to: url) != nil {
                applied += 1
            } else {
                skipped += 1
            }
        }
        UserDefaults.standard.set(
            originals, forKey: originalsKey)
        if force || applied > 0 || skipped > 0 {
            lcSetGoLog("fix file import apply "
                + "applied=\(applied) already=\(already) "
                + "skipped=\(skipped)")
        }
    }

    private static func restoreAll() {
        let originals = UserDefaults.standard
            .dictionary(forKey: originalsKey)
            as? [String: Bool] ?? [:]
        var restored = 0, skipped = 0
        for (identity, url) in appInfoFiles() {
            guard let original = originals[identity]
            else { continue }
            if writeValue(original, to: url) != nil {
                restored += 1
            } else {
                skipped += 1
            }
        }
        UserDefaults.standard.removeObject(
            forKey: originalsKey)
        lcSetGoLog("fix file import restore "
            + "restored=\(restored) skipped=\(skipped) "
            + "recorded=\(originals.count)")
    }

    // MARK: LCAppInfo getter/setter hook
    //
    // Own methods of the ObjC LCAppInfo class.
    // Master on: getter reads true (settings page
    // agrees with the file), setter forced true.
    // Master off: untouched original behavior.
    // Any lookup miss fails closed to file-only.
    private static func installHooks() {
        guard !hookInstalled else { return }
        let getterSel = Selector(("fixFilePickerNew"))
        let setterSel = Selector(("setFixFilePickerNew:"))
        guard let cls = NSClassFromString("LCAppInfo"),
              let getter = class_getInstanceMethod(
                  cls, getterSel),
              let setter = class_getInstanceMethod(
                  cls, setterSel)
        else {
            lcSetGoLog("fix file import hook skipped: "
                + "LCAppInfo/fixFilePickerNew not found")
            return
        }
        let originalGetter =
            method_getImplementation(getter)
        typealias GetterFn = @convention(c)
            (NSObject, Selector) -> Bool
        let getterBlock: @convention(block)
            (NSObject) -> Bool = { obj in
            if enabled { return true }
            return unsafeBitCast(
                originalGetter, to: GetterFn.self)(
                    obj, getterSel)
        }
        method_setImplementation(
            getter,
            imp_implementationWithBlock(getterBlock))
        let originalSetter =
            method_getImplementation(setter)
        typealias SetterFn = @convention(c)
            (NSObject, Selector, Bool) -> Void
        let setterBlock: @convention(block)
            (NSObject, Bool) -> Void = { obj, value in
            unsafeBitCast(
                originalSetter, to: SetterFn.self)(
                    obj, setterSel, enabled ? true : value)
        }
        method_setImplementation(
            setter,
            imp_implementationWithBlock(setterBlock))
        hookInstalled = true
        lcSetGoLog("fix file import hook installed "
            + "on LCAppInfo")
    }
}

// MARK: - 多任务模式 master switch (1.20.0)
//
// Jonny: 开启后 LC 设置-多任务前 6 项默认打开
// （默认多任务启动、默认最大化、单窗口模式、
// 自动结束画中画、跳过终止提示、终止后自动
// 重启）. Upstream LCMultitaskSettingView keys
// and domains verbatim: the first two live in
// standard defaults (AppStorage without store;
// LCAppModel/DecoratedAppSceneViewController
// read standard/lcUserDefaults), the other four
// in the app-group suite. On records originals
// then writes all true; off restores originals
// and clears the record. Suite unavailable =
// shared keys skipped, logged (fail closed).
enum LCSetGoMultitaskMode {
    static let defaultsKey = "LCSetGoMultitaskModeAll"
    private static let originalsKey =
        "LCSetGoMultitaskModeOriginals"

    private static let standardKeys = [
        "LCLaunchInMultitaskMode",
        "LCLaunchMultitaskMaximized",
        // 静默切换 app (Jonny, same version):
        // LCSwitchAppWithoutAsking lives in main
        // Settings upstream, but switching apps
        // without asking is part of the multitask
        // workflow, so it rides this switch as a
        // seventh key instead of a ninth card.
        "LCSwitchAppWithoutAsking",
    ]
    private static let sharedKeys = [
        "LCMaxOneAppOnStage",
        "LCAutoEndPiP",
        "LCSkipTerminatedScreen",
        "LCRestartTerminatedApp",
    ]

    static var enabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var lastEnforceAt = Date.distantPast

    private static func sharedDefaults() -> UserDefaults? {
        guard let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
              cls.responds(to: Selector(("appGroupID"))),
              let gid = cls.perform(Selector(("appGroupID")))?
                  .takeUnretainedValue() as? String
        else { return nil }
        return UserDefaults(suiteName: gid)
    }

    static func install() {
        if enabled { applyAll(force: true) }
    }

    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        lcSetGoLog("multitask mode switch=\(on)")
        if on {
            applyAll(force: true)
        } else {
            restoreAll()
        }
    }

    static func enforceIfEnabled() {
        guard enabled,
              Date().timeIntervalSince(lastEnforceAt) > 15
        else { return }
        applyAll(force: false)
    }

    private static func applyAll(force: Bool) {
        lastEnforceAt = Date()
        var originals = UserDefaults.standard
            .dictionary(forKey: originalsKey)
            as? [String: Bool] ?? [:]
        var applied = 0, already = 0, skipped = 0
        let shared = sharedDefaults()
        let groups: [(UserDefaults?, [String])] = [
            (UserDefaults.standard, standardKeys),
            (shared, sharedKeys),
        ]
        for (defaults, keys) in groups {
            guard let defaults else {
                skipped += keys.count
                continue
            }
            for key in keys {
                let current = defaults.bool(forKey: key)
                if originals[key] == nil {
                    originals[key] = current
                }
                if current {
                    already += 1
                } else {
                    defaults.set(true, forKey: key)
                    applied += 1
                }
            }
        }
        UserDefaults.standard.set(
            originals, forKey: originalsKey)
        if force || applied > 0 || skipped > 0 {
            lcSetGoLog("multitask mode apply "
                + "applied=\(applied) already=\(already) "
                + "skipped=\(skipped)")
        }
    }

    private static func restoreAll() {
        let originals = UserDefaults.standard
            .dictionary(forKey: originalsKey)
            as? [String: Bool] ?? [:]
        var restored = 0, skipped = 0
        let shared = sharedDefaults()
        let groups: [(UserDefaults?, [String])] = [
            (UserDefaults.standard, standardKeys),
            (shared, sharedKeys),
        ]
        for (defaults, keys) in groups {
            guard let defaults else {
                skipped += keys.count
                continue
            }
            for key in keys {
                guard let original = originals[key]
                else { continue }
                defaults.set(original, forKey: key)
                restored += 1
            }
        }
        UserDefaults.standard.removeObject(
            forKey: originalsKey)
        lcSetGoLog("multitask mode restore "
            + "restored=\(restored) skipped=\(skipped) "
            + "recorded=\(originals.count)")
    }
}

// MARK: - 模块自动签名 (1.21.0)
//
// Jonny: 面板加「模块自动签名」默认开，插件和
// 模块自动签名，包含新添加/新导入的. Upstream
// blind spot: signTweaks only signs one folder
// non-recursively (guest launch signs the app's
// folder + Tweaks root top level), so UIAddOns/
// and global/ — subfolders — are never auto-
// signed; a dylib dropped in via Files or left
// signed by a previous certificate stays invalid
// until someone manually taps 签名 per folder.
// Fix: on launch (and foreground return, throttled)
// recursively scan Documents/Tweaks + app-group
// LiveContainer/Tweaks for .dylib and .framework
// main binaries, keep only signature-invalid ones
// (upstream checkCodeSignature semantics:
// F_ADDFILESIGS_RETURN + F_CHECK_LV library
// validation), batch-sign them through the host's
// own LCUtils.signFilesWithURLs (the route Set
// self-update already proves on device), then
// prompt restart — TweakLoader dlopens before Set
// runs, so this launch cannot be rescued, only
// the next. No certificate (JIT mode) = skip with
// a log line; that mode needs no signing at all.
// Fail closed throughout: unknown layout, missing
// signer, unreadable file = skip, never guess.
enum LCSetGoAutoSign {
    static let defaultsKey = "LCSetGoAutoSignModules"

    /// Default ON: unset key reads as on (Jonny).
    static var enabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: defaultsKey) == nil
            || defaults.bool(forKey: defaultsKey)
    }

    private static var inFlight = false
    private static var lastCheckAt = Date.distantPast
    private static var observerInstalled = false
    /// path -> "size-mtime" already signed this
    /// launch; a file still invalid after signing
    /// (same state) is not re-signed in a loop.
    private static var signedState: [String: String] = [:]

    static func install() {
        if !observerInstalled {
            observerInstalled = true
            NotificationCenter.default.addObserver(
                forName: UIApplication
                    .didBecomeActiveNotification,
                object: nil, queue: .main) { _ in
                    checkIfEnabled(force: false)
                }
        }
        // Let the host UI settle first; signing is
        // async and the restart prompt needs a
        // presenter anyway.
        lcSetGoLog("auto sign install enabled="
            + "\(enabled) cert=\(hasCertificate()) "
            + "signer=\(signerAvailable())")
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 2) {
            checkIfEnabled(force: true)
        }
        // 续6: second pass catches modules imported
        // while LC was launching / first scan raced
        // the import, and unsticks a wedged inFlight.
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 12) {
            checkIfEnabled(force: true)
        }
    }

    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        lcSetGoLog("auto sign switch=\(on)")
        if on { checkIfEnabled(force: true) }
    }

    private static func checkIfEnabled(force: Bool) {
        guard enabled, !inFlight else { return }
        if !force,
           Date().timeIntervalSince(lastCheckAt) < 60 {
            return
        }
        lastCheckAt = Date()
        inFlight = true
        DispatchQueue.global(qos: .utility).async {
            let invalid = scanInvalidModules()
            DispatchQueue.main.async {
                guard let invalid else {
                    inFlight = false
                    return
                }
                if invalid.isEmpty {
                    inFlight = false
                    return
                }
                sign(invalid)
            }
        }
    }

    // MARK: Scan

    /// nil = cannot check (no certificate / no
    /// signer), already logged; [] = all valid.
    private static func scanInvalidModules() -> [URL]? {
        guard hasCertificate() else {
            lcSetGoLog("auto sign skipped: no certificate "
                + "(JIT mode, signing not needed)")
            return nil
        }
        guard signerAvailable() else {
            lcSetGoLog("auto sign skipped: "
                + "LCUtils.signFilesWithURLs missing")
            return nil
        }
        let candidates = moduleFiles()
        var invalid: [URL] = []
        var valid = 0, alreadySigned = 0
        for url in candidates {
            if signatureValid(url) {
                valid += 1
            } else if signedState[url.path]
                        == fileState(url) {
                alreadySigned += 1
            } else {
                invalid.append(url)
            }
        }
        lcSetGoLog("auto sign scan total=\(candidates.count) "
            + "valid=\(valid) invalid=\(invalid.count) "
            + "alreadySigned=\(alreadySigned)")
        for url in invalid {
            lcSetGoLog("auto sign invalid: "
                + url.path.replacingOccurrences(
                    of: NSHomeDirectory(), with: "~"))
        }
        return invalid
    }

    private static func hasCertificate() -> Bool {
        // 续6: empty-string password is a real
        // certificate (no-password .p12); the old
        // !isEmpty check skipped signing entirely
        // for those. Certificate present = password
        // key exists (even empty) OR LCUtils has
        // certificate data loaded.
        if let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
           cls.responds(to: Selector(
                ("certificatePassword"))),
           cls.perform(Selector(
                ("certificatePassword")))?
                  .takeUnretainedValue() != nil {
            return true
        }
        if let cls = NSClassFromString("LCUtils")
                as? NSObject.Type,
           cls.responds(to: Selector(
                ("certificateData"))),
           let data = cls.perform(Selector(
                ("certificateData")))?
                  .takeUnretainedValue() as? Data,
           !data.isEmpty {
            return true
        }
        return false
    }

    private static func signerAvailable() -> Bool {
        guard let cls = NSClassFromString("LCUtils")
                as? NSObject.Type else { return false }
        return cls.responds(to: Selector(
            ("signFilesWithURLs:completionHandler:")))
    }

    private static func tweakRoots() -> [URL] {
        let fm = FileManager.default
        var roots: [URL] = []
        if let docs = fm.urls(
            for: .documentDirectory,
            in: .userDomainMask).first {
            roots.append(docs.appending(path: "Tweaks"))
        }
        if let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
           cls.responds(to: Selector(("appGroupID"))),
           let gid = cls.perform(Selector(("appGroupID")))?
               .takeUnretainedValue() as? String,
           let group = fm.containerURL(
               forSecurityApplicationGroupIdentifier: gid) {
            roots.append(group.appending(
                path: "LiveContainer/Tweaks"))
        }
        var seen = Set<String>()
        return roots.filter {
            seen.insert($0.standardizedFileURL.path).inserted
        }
    }

    /// Recursive .dylib + .framework main binaries.
    /// .disabled folders/files are skipped (not
    /// loaded; re-enabling is caught next check),
    /// framework internals are not descended into
    /// (upstream signs the main binary only).
    private static func moduleFiles() -> [URL] {
        let fm = FileManager.default
        var files: [URL] = []
        var seen = Set<String>()
        for root in tweakRoots() {
            guard let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .isRegularFileKey,
                ],
                options: [.skipsHiddenFiles])
            else { continue }
            for case let url as URL in enumerator {
                let name = url.lastPathComponent
                let values = try? url.resourceValues(
                    forKeys: [.isDirectoryKey,
                              .isRegularFileKey])
                if values?.isDirectory == true {
                    if name.hasSuffix(".disabled") {
                        enumerator.skipDescendants()
                    } else if name.hasSuffix(".framework") {
                        enumerator.skipDescendants()
                        // 续6: manually imported frameworks
                        // may lack CFBundleExecutable;
                        // fall back to the conventional
                        // binary name inside the bundle.
                        let fallback = url.appending(
                            path: String(name.dropLast(
                                ".framework".count)))
                        let executable = Bundle(url: url)?
                            .executableURL
                            ?? (fm.fileExists(
                                atPath: fallback.path)
                                ? fallback : nil)
                        if let executable,
                           seen.insert(executable
                               .standardizedFileURL.path)
                               .inserted {
                            files.append(executable)
                        }
                    }
                } else if values?.isRegularFile == true,
                          name.hasSuffix(".dylib"),
                          seen.insert(url
                              .standardizedFileURL.path)
                              .inserted {
                    files.append(url)
                }
            }
        }
        return files
    }

    private static func fileState(_ url: URL) -> String {
        let attrs = try? FileManager.default
            .attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? NSNumber)?
            .int64Value ?? -1
        let mtime = (attrs?[.modificationDate] as? Date)?
            .timeIntervalSince1970 ?? -1
        return "\(size)-\(mtime)"
    }

    // MARK: Signature validity (upstream semantics)

    private typealias CheckFn =
        @convention(c) (UnsafePointer<CChar>) -> Bool
    private static var hostCheck: CheckFn? = {
        let rtldDefault = UnsafeMutableRawPointer(
            bitPattern: -2)
        guard let sym = dlsym(
            rtldDefault, "checkCodeSignature")
        else { return nil }
        return unsafeBitCast(sym, to: CheckFn.self)
    }()

    private static func signatureValid(_ url: URL) -> Bool {
        if let hostCheck {
            return url.path.withCString { hostCheck($0) }
        }
        return ownSignatureValid(url)
    }

    /// checkCodeSignature reimplemented: parse the
    /// arm64 slice, find LC_CODE_SIGNATURE, then
    /// F_ADDFILESIGS_RETURN + F_CHECK_LV exactly as
    /// upstream LCMachOUtils does. Any parse miss =
    /// invalid (it gets signed; signing a valid
    /// file is harmless, skipping an invalid one
    /// is the bug being fixed).
    private static func ownSignatureValid(
        _ url: URL
    ) -> Bool {
        guard let slice = arm64Slice(url),
              let signature = codeSignature(
                  url, sliceOffset: slice)
        else { return false }
        let fd = open(url.path, O_RDONLY)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var siginfo = FSignatures(
            fs_file_start: Int64(slice),
            fs_blob_start: UnsafeMutableRawPointer(
                bitPattern: UInt(signature.offset)),
            fs_blob_size: signature.size)
        let addResult = withUnsafeMutablePointer(
            to: &siginfo) {
            lcSetGoFcntl(fd, 97, UnsafeMutableRawPointer($0))
        }
        guard addResult != -1 else { return false }
        var message = [CChar](repeating: 0, count: 512)
        let checkResult = message.withUnsafeMutableBufferPointer {
            buffer -> Int32 in
            var checkInfo = FCheckLV(
                lv_file_start: Int64(slice),
                lv_error_message_size: buffer.count,
                lv_error_message: UnsafeMutableRawPointer(
                    buffer.baseAddress))
            return withUnsafeMutablePointer(to: &checkInfo) {
                lcSetGoFcntl(
                    fd, 98, UnsafeMutableRawPointer($0))
            }
        }
        return checkResult == 0
    }

    private struct FSignatures {
        var fs_file_start: Int64
        var fs_blob_start: UnsafeMutableRawPointer?
        var fs_blob_size: Int
    }

    private struct FCheckLV {
        var lv_file_start: Int64
        var lv_error_message_size: Int
        var lv_error_message: UnsafeMutableRawPointer?
    }

    private static func readBytes(
        _ url: URL, offset: UInt64, count: Int
    ) -> Data? {
        guard let handle = try? FileHandle(
            forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        try? handle.seek(toOffset: offset)
        return try? handle.read(upToCount: count)
    }

    /// Offset of the arm64 slice (0 for thin).
    private static func arm64Slice(_ url: URL) -> UInt64? {
        guard let head = readBytes(
            url, offset: 0, count: 8), head.count == 8
        else { return nil }
        let magicBE = head.withUnsafeBytes {
            $0.loadUnaligned(as: UInt32.self).bigEndian
        }
        if magicBE == 0xfeedfacf {
            // Thin 64-bit; verify arm64 cputype.
            let cputype = head.withUnsafeBytes {
                $0.loadUnaligned(
                    fromByteOffset: 4, as: UInt32.self)
            }
            return cputype == 0x0100_000c ? 0 : nil
        }
        guard magicBE == 0xcafebabe
                || magicBE == 0xcafebabf else { return nil }
        let is64 = magicBE == 0xcafebabf
        let nfat = Int(head.withUnsafeBytes {
            $0.loadUnaligned(
                fromByteOffset: 4, as: UInt32.self).bigEndian
        })
        guard nfat > 0, nfat < 64 else { return nil }
        let entrySize = is64 ? 32 : 20
        guard let entries = readBytes(
            url, offset: 8, count: nfat * entrySize),
              entries.count == nfat * entrySize
        else { return nil }
        for index in 0..<nfat {
            let base = index * entrySize
            let cputype = entries.withUnsafeBytes {
                $0.loadUnaligned(
                    fromByteOffset: base,
                    as: UInt32.self).bigEndian
            }
            guard cputype == 0x0100_000c else { continue }
            if is64 {
                return entries.withUnsafeBytes {
                    $0.loadUnaligned(
                        fromByteOffset: base + 8,
                        as: UInt64.self).bigEndian
                }
            }
            return UInt64(entries.withUnsafeBytes {
                $0.loadUnaligned(
                    fromByteOffset: base + 8,
                    as: UInt32.self).bigEndian
            })
        }
        return nil
    }

    private static func codeSignature(
        _ url: URL, sliceOffset: UInt64
    ) -> (offset: UInt32, size: Int)? {
        guard let header = readBytes(
            url, offset: sliceOffset, count: 32),
              header.count == 32 else { return nil }
        let ncmds = Int(header.withUnsafeBytes {
            $0.loadUnaligned(
                fromByteOffset: 16, as: UInt32.self)
        })
        let sizeofcmds = Int(header.withUnsafeBytes {
            $0.loadUnaligned(
                fromByteOffset: 20, as: UInt32.self)
        })
        guard ncmds > 0, ncmds < 512,
              sizeofcmds > 0, sizeofcmds < 1_048_576,
              let commands = readBytes(
                  url, offset: sliceOffset + 32,
                  count: sizeofcmds),
              commands.count == sizeofcmds
        else { return nil }
        var offset = 0
        for _ in 0..<ncmds {
            guard offset + 8 <= commands.count else {
                return nil
            }
            let cmd = commands.withUnsafeBytes {
                $0.loadUnaligned(
                    fromByteOffset: offset, as: UInt32.self)
            }
            let cmdsize = Int(commands.withUnsafeBytes {
                $0.loadUnaligned(
                    fromByteOffset: offset + 4,
                    as: UInt32.self)
            })
            guard cmdsize >= 8,
                  offset + cmdsize <= commands.count
            else { return nil }
            if cmd == 0x1d {  // LC_CODE_SIGNATURE
                guard cmdsize >= 16 else { return nil }
                let dataoff = commands.withUnsafeBytes {
                    $0.loadUnaligned(
                        fromByteOffset: offset + 8,
                        as: UInt32.self)
                }
                let datasize = commands.withUnsafeBytes {
                    $0.loadUnaligned(
                        fromByteOffset: offset + 12,
                        as: UInt32.self)
                }
                guard datasize > 0 else { return nil }
                return (dataoff, Int(datasize))
            }
            offset += cmdsize
        }
        return nil
    }

    // MARK: Batch sign + restart prompt

    private static func sign(_ urls: [URL]) {
        guard let cls = NSClassFromString("LCUtils")
                as? NSObject.Type else {
            inFlight = false
            return
        }
        lcSetGoLog("auto sign signing count=\(urls.count)")
        // 续6: if the host completion never fires,
        // inFlight would wedge auto-sign for the
        // whole launch; release after 60s.
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 60) {
            if inFlight {
                inFlight = false
                lcSetGoLog("auto sign inFlight watchdog "
                    + "released (no completion in 60s)")
            }
        }
        let block: @convention(block)
            (Bool, NSError?) -> Void = { success, error in
            DispatchQueue.main.async {
                inFlight = false
                if success {
                    for url in urls {
                        signedState[url.path] =
                            fileState(url)
                    }
                    lcSetGoLog("auto sign done "
                        + "count=\(urls.count)")
                    presentRestartPrompt(count: urls.count)
                } else {
                    lcSetGoLog("auto sign failed: "
                        + (error?.localizedDescription
                           ?? "unknown"))
                }
            }
        }
        _ = cls.perform(
            Selector(("signFilesWithURLs:completionHandler:")),
            with: urls as NSArray, with: block)
    }

    private static func presentRestartPrompt(
        count: Int, attempt: Int = 0
    ) {
        guard let presenter = topPresenter() else {
            if attempt < 15 {
                DispatchQueue.main.asyncAfter(
                    deadline: .now() + 1) {
                    presentRestartPrompt(
                        count: count, attempt: attempt + 1)
                }
            } else {
                lcSetGoLog("auto sign prompt dropped: "
                    + "no presenter")
            }
            return
        }
        let alert = UIAlertController(
            title: "模块自动签名完成",
            message: "已签名 \(count) 个模块，"
                + "重启 LiveContainer 生效",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(
            title: "稍后重启", style: .cancel) { _ in
            lcSetGoLog("auto sign restart dismissed")
        })
        alert.addAction(UIAlertAction(
            title: "立即重启", style: .default) { _ in
            LCSetGoPanelViewController.relaunchHost()
        })
        presenter.present(alert, animated: true)
        lcSetGoLog("auto sign prompt shown count=\(count)")
    }

    private static func topPresenter()
        -> UIViewController? {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene,
                  scene.activationState == .foregroundActive
            else { continue }
            let window = windowScene.windows.first(
                where: { $0.isKeyWindow })
                ?? windowScene.windows.first
            guard var top = window?.rootViewController
            else { continue }
            while let presented = top.presentedViewController {
                if presented is UIAlertController {
                    return nil
                }
                top = presented
            }
            return top
        }
        return nil
    }
}

@_silgen_name("fcntl")
private func lcSetGoFcntl(
    _ fd: Int32, _ cmd: Int32,
    _ arg: UnsafeMutableRawPointer
) -> Int32

// MARK: - Re-hide hidden apps (1.18.2)
//
// 1.18.0/1.18.1 flipped SharedModel.
// isHiddenAppUnlocked via the host framework's
// symbol table (DataManager.shared.model +
// Sbvg/Sbvs accessors). Jonny device: footer
// unlock stock-OK, blank/footer re-hide dead.
// Root cause, verified against a shipped host
// binary (3.8.16 nightly framework): whole-module
// optimization internalizes SharedModel/
// DataManager — NO accessor symbols exist in the
// binary at all, so isUnlocked was always nil and
// attachRelockTap returned before attaching any
// recognizer. (SourceBox's apps/hiddenApps symbol
// route has the same flaw; its uninstall sync
// never device-verified.)
//
// New route, verified on macOS (same Darwin
// Combine) with a SharedModel mimic:
// - model: Mirror(appListVC).sharedModel.
// - read: Mirror _isHiddenAppUnlocked ->
//   Published storage -> .value(Bool) or
//   .publisher -> subject.currentValue.
// - write: objectWillChange.send() FIRST (it
//   converts storage to publisher state), then
//   ivar offset of _isHiddenAppUnlocked (runtime
//   class_copyIvarList, never guessed) -> word0
//   is the PublishedSubject, tag byte at +8 == 1,
//   subject's currentValue ivar byte flips.
//   Getter flips, willChange fires, host
//   update() sees unlocked change and refreshes.
// - blank unlock prefers the host's own footer
//   onTripleTap closure (Mirror) = stock
//   unlockHiddenApps/FaceID path; own FaceID +
//   write is only the fallback.
// Every step sanity-checked, fail-closed, logged.
enum LCSetGoHiddenApps {
    /// Set from the capsule tick (App page VC).
    static weak var hostViewController: UIViewController?
    /// Footer label for the stock unlock closure.
    static weak var footerView: UIView?
    private static var diagnosticLogged = false

    static func model() -> AnyObject? {
        guard let vc = hostViewController,
              let child = Mirror(reflecting: vc).children
                  .first(where: { $0.label == "sharedModel" }),
              String(describing: type(of: child.value))
                  .hasSuffix("SharedModel")
        else { return nil }
        return child.value as AnyObject
    }

    private static func ivarOffset(
        _ obj: AnyObject, _ name: String
    ) -> Int? {
        var count: UInt32 = 0
        guard let ivars = class_copyIvarList(
            type(of: obj), &count) else { return nil }
        defer { free(ivars) }
        for i in 0..<Int(count)
        where String(cString: ivar_getName(ivars[i])!)
                == name {
            return ivar_getOffset(ivars[i])
        }
        return nil
    }

    /// nil = interface unavailable (fail closed).
    static var isUnlocked: Bool? {
        guard let model = model(),
              let published = Mirror(reflecting: model)
                  .children.first(where: {
                      $0.label == "_isHiddenAppUnlocked"
                  })?.value,
              let storage = Mirror(reflecting: published)
                  .children.first(where: {
                      $0.label == "storage"
                  })?.value,
              let inner = Mirror(reflecting: storage)
                  .children.first
        else { return nil }
        if inner.label == "value" {
            return inner.value as? Bool
        }
        if inner.label == "publisher",
           let subject = Mirror(reflecting: inner.value)
               .children.first(where: {
                   $0.label == "subject"
               })?.value {
            return Mirror(reflecting: subject).children
                .first(where: {
                    $0.label == "currentValue"
                })?.value as? Bool
        }
        return nil
    }

    private static func sendWillChangeGeneric<
        T: ObservableObject
    >(_ obj: T) -> Bool {
        if let publisher = obj.objectWillChange
            as? ObservableObjectPublisher {
            publisher.send()
            return true
        }
        return false
    }

    private static func sendWillChange(
        _ obj: AnyObject
    ) -> Bool {
        guard let observable = obj as? any ObservableObject
        else { return false }
        return sendWillChangeGeneric(observable)
    }

    @discardableResult
    static func setUnlocked(_ value: Bool) -> Bool {
        guard let model = model(),
              let offset = ivarOffset(
                  model, "_isHiddenAppUnlocked")
        else {
            lcSetGoLog("hidden setUnlocked(\(value)) "
                + "unavailable: model/ivar missing")
            return false
        }
        // Send first: accessing objectWillChange
        // converts Published storage to publisher
        // state, so layout must be read after.
        let sent = sendWillChange(model)
        let base = Unmanaged.passUnretained(model)
            .toOpaque()
        let tag = base.load(
            fromByteOffset: offset + 8, as: UInt8.self)
        var detail = "offset=\(offset) tag=\(tag) "
            + "willChangeSent=\(sent)"
        if tag == 1 {
            let word = base.load(
                fromByteOffset: offset, as: UInt.self)
            guard let subjectPtr = UnsafeMutableRawPointer(
                    bitPattern: word)
            else {
                lcSetGoLog("hidden setUnlocked(\(value)) "
                    + "failed: subject nil \(detail)")
                return false
            }
            let subject = Unmanaged<AnyObject>
                .fromOpaque(subjectPtr)
                .takeUnretainedValue()
            guard String(describing: type(of: subject))
                    .contains("PublishedSubject"),
                  let valueOffset = ivarOffset(
                      subject, "currentValue")
            else {
                lcSetGoLog("hidden setUnlocked(\(value)) "
                    + "failed: subject shape \(detail) "
                    + "type=\(type(of: subject))")
                return false
            }
            let bytes = subjectPtr
                .assumingMemoryBound(to: UInt8.self)
            guard bytes[valueOffset] == 0
                    || bytes[valueOffset] == 1
            else {
                lcSetGoLog("hidden setUnlocked(\(value)) "
                    + "failed: currentValue byte="
                    + "\(bytes[valueOffset]) \(detail)")
                return false
            }
            detail += " currentValueOffset=\(valueOffset)"
            bytes[valueOffset] = value ? 1 : 0
        } else if tag == 0 {
            base.assumingMemoryBound(to: UInt8.self)[
                offset] = value ? 1 : 0
        } else {
            lcSetGoLog("hidden setUnlocked(\(value)) "
                + "failed: unknown tag \(detail)")
            return false
        }
        let ok = isUnlocked == value
        lcSetGoLog("hidden setUnlocked(\(value)) "
            + "ok=\(ok) \(detail)")
        return ok
    }

    @discardableResult
    static func relock() -> Bool { setUnlocked(false) }

    /// One-time interface diagnostic for the log.
    static func logDiagnosticIfNeeded() {
        guard !diagnosticLogged else { return }
        diagnosticLogged = true
        let model = model()
        lcSetGoLog("hidden interface model="
            + "\(model.map { String(describing: type(of: $0)) } ?? "nil") "
            + "ivarOffset="
            + "\(model.flatMap { ivarOffset($0, "_isHiddenAppUnlocked") } ?? -1) "
            + "isUnlocked="
            + "\(isUnlocked.map(String.init(describing:)) ?? "nil")")
    }

    private static var unlockInFlight = false

    /// Blank-area unlock: stock footer closure
    /// first (host unlockHiddenApps -> FaceID),
    /// own FaceID + write only as fallback.
    static func unlock() {
        guard isUnlocked == false, !unlockInFlight else {
            return
        }
        if let footer = footerView,
           let child = Mirror(reflecting: footer)
               .children.first(where: {
                   $0.label == "onTripleTap"
               }),
           let closure = child.value as? () -> Void {
            lcSetGoLog("hidden unlock via stock "
                + "footer closure")
            closure()
            return
        }
        unlockInFlight = true
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(
                .deviceOwnerAuthentication, error: &error)
        else {
            unlockInFlight = false
            if let error = error, error.code
                    == LAError.passcodeNotSet.rawValue {
                lcSetGoLog("hidden unlock: no passcode, "
                    + "showing (upstream parity)")
                setUnlocked(true)
            } else {
                lcSetGoLog("hidden unlock unavailable: "
                    + "\(error?.localizedDescription ?? "?")")
            }
            return
        }
        var reason = Bundle.main.localizedString(
            forKey: "lc.utils.requireAuthentication",
            value: nil, table: nil)
        if reason == "lc.utils.requireAuthentication" {
            reason = "验证以显示隐藏 App"
        }
        context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: reason
        ) { success, evaluationError in
            DispatchQueue.main.async {
                unlockInFlight = false
                if success {
                    let ok = setUnlocked(true)
                    lcSetGoLog("hidden apps unlocked "
                        + "(blank 5 taps) ok=\(ok)")
                } else if let laError
                        = evaluationError as? LAError,
                        laError.code == .userCancel
                            || laError.code == .appCancel {
                    lcSetGoLog("hidden unlock cancelled")
                } else {
                    lcSetGoLog("hidden unlock failed: "
                        + "\(evaluationError?.localizedDescription ?? "?")")
                }
            }
        }
    }
}

// MARK: - Capsule on the App page

final class LCSetGoCapsuleController: NSObject,
    UIGestureRecognizerDelegate,
    PHPickerViewControllerDelegate {
    static let shared = LCSetGoCapsuleController()

    private var capsule: UIView?
    private weak var hostView: UIView?
    /// Fallback capsule centerY: measured "App" glyph
    /// center at rest (Jonny confirmed in 1.0.12).
    private static let baseCenterY: CGFloat = 138
    private weak var appListVC: UIViewController?
    private var timer: Timer?
    private var started = false
    // 1.11.0 auto update check (Jonny); 1.13.0: the
    // 6-hour throttle meant a same-evening release
    // never popped (Jonny: 仍没有自动检查更新和
    // 更新弹窗) — now once per launch, re-armed on
    // foreground return after 10 minutes. A found
    // update waits here until the App page is
    // frontmost to pop the alert, and 稍后
    // suppresses that version for this launch.
    private var autoCheckInFlight = false
    private var autoCheckDoneThisLaunch = false
    private var autoCheckNextAllowed = Date.distantPast
    private var pendingUpdate: (version: String, notes: String)?
    private var dismissedUpdateVersion: String?
    private var lastPendingBlockLog = ""
    // 1.12.0: gear lives in the top-left nav capsule
    // replacing 「？」; gearInBar true hides the old
    // top-right capsule. False (not found / SideStore
    // icon there) keeps the old capsule — never both
    // missing. Placement changes are logged once.
    private var gearInBar = false
    private var lastGearPlacementLog = ""
    private var gearHookInstalled = false
    // 1.16.0 App-grid decoration state.
    private var versionByName: [String: String] = [:]
    private var versionScanAt = Date.distantPast
    private var lastGridDecorLog = ""
    // 1.18.0 re-hide tap counter: only taps made
    // while hidden apps are already unlocked count.
    private var relockTapCount = 0
    private var relockLastTapAt = Date.distantPast
    private var relockUnavailableLogged = false
    // 1.22.0 App-page wallpaper (Jonny): long-press
    // the gear -> 设置壁纸 / 恢复默认壁纸 (disabled
    // until one is set). Image persists in
    // Documents/LCSetGo/wallpaper.jpg; applied as
    // the grid collection's backgroundView (fixed,
    // behind cells, never blocks taps/scroll).
    private var wallpaperImage: UIImage?
    private var wallpaperCacheLoaded = false
    private var wallpaperApplied = false
    private var wallpaperMenuHas: Bool?

    func start() {
        guard !started else { return }
        started = true
        lcSetGoLog("capsule controller started")
        LCSetGoNoCurl.install()
        lcSetGoLog("start step nocurl done")
        LCSetGoDefaultOverwrite.install()
        lcSetGoLog("start step defaultoverwrite done")
        LCSetGoDownloadBar.install()
        lcSetGoLog("start step downloadbar done")
        LCSetGoWindowBar.install()
        lcSetGoLog("start step windowbar done")
        LCSetGoDockCleanup.runOnce()
        lcSetGoLog("start step dockcleanup done")
        LCSetGoTrafficLights.install()
        lcSetGoLog("start step traffic done")
        LCSetGoQuickDock.install()
        lcSetGoLog("start step quickdock done")
        LCSetGoFixFileImport.install()
        lcSetGoLog("start step fixfileimport done")
        LCSetGoMultitaskMode.install()
        lcSetGoLog("start step multitaskmode done")
        LCSetGoAutoSign.install()
        lcSetGoLog("start step autosign done")
        LCSetGoFloatingButton.installHost()
        lcSetGoLog("start step floatingbutton done")
        LCSetGoNewUI.install()
        lcSetGoLog("start step newui done")
        installGearHooks()
        lcSetGoLog("start step gearbar done")
        NotificationCenter.default.addObserver(
            self, selector: #selector(tabChanged),
            name: Notification.Name("LCUITabSelectionDidChangeNotification"), object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(appBecameActive),
            name: UIApplication.didBecomeActiveNotification, object: nil)
        // Lightweight watchdog: the App page VC appears after
        // SwiftUI builds the tab view; poll until attached, then
        // keep a slow tick to survive host rebuilds of the page.
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        refresh()
    }

    @objc private func tabChanged() {
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    /// 1.13.0: returning to the foreground re-arms
    /// the auto check when the last successful one
    /// is over 10 minutes old, so a release that
    /// lands while LC sits in the background still
    /// pops on return.
    @objc private func appBecameActive() {
        let last = UserDefaults.standard.double(
            forKey: "LCSetGoLastAutoUpdateCheck")
        if Date().timeIntervalSince1970 - last >= 10 * 60 {
            autoCheckDoneThisLaunch = false
        }
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    /// Current host tab tag via the official helper, nil if the
    /// interface is unavailable (fail closed: hide).
    private func selectedTab() -> String? {
        guard let helper = NSClassFromString("LCUITweakHelper") as? NSObject.Type,
              helper.responds(to: Selector(("selectedTab"))) else { return nil }
        return helper.perform(Selector(("selectedTab")))?.takeUnretainedValue() as? String
    }

    private func findAppListViewController() -> UIViewController? {
        var roots: [UIViewController] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if let root = window.rootViewController { roots.append(root) }
            }
        }
        func search(_ vc: UIViewController) -> UIViewController? {
            if NSStringFromClass(type(of: vc)).hasSuffix("LCAppListViewController") {
                return vc
            }
            for child in vc.children {
                if let found = search(child) { return found }
            }
            if let presented = vc.presentedViewController {
                return search(presented)
            }
            return nil
        }
        for root in roots {
            if let found = search(root) { return found }
        }
        return nil
    }

    // MARK: Gear in the top-left capsule (1.12.0)
    //
    // Upstream updateToolbar() rebuilds
    // leftBarButtonItems on every refresh, so the
    // ? -> gear swap must re-run after each rebuild:
    // hooks on the VC's OWN viewWillAppear: /
    // setEditing:animated: (verified in its own
    // method list, parent untouched — 1.8.2 lesson)
    // swap synchronously before the page shows, and
    // the 0.7s refresh tick backstops rebuilds from
    // installing-state changes. Any miss fails
    // closed to the old top-right capsule.

    private func installGearHooks() {
        guard !gearHookInstalled else { return }
        gearHookInstalled = true
        guard let cls = NSClassFromString(
            "LiveContainerSwiftUI.LCAppListViewController")
            ?? NSClassFromString("LCAppListViewController") else {
            lcSetGoLog("gear bar hook skipped: LCAppListViewController not found")
            return
        }
        hookOwnMethod(cls, Selector(("viewWillAppear:")))
        hookOwnMethod(cls, Selector(("setEditing:animated:")))
    }

    private func hookOwnMethod(_ cls: AnyClass, _ sel: Selector) {
        guard let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("gear bar hook skipped: \(sel) not found")
            return
        }
        var count: UInt32 = 0
        let methods = class_copyMethodList(cls, &count)
        var own = false
        if let methods {
            for i in 0..<Int(count)
            where method_getName(methods[i]) == sel {
                own = true
            }
            free(methods)
        }
        guard own else {
            // Inherited method: replacing it would hook
            // every VC (1.8.2). Tick backstop only.
            lcSetGoLog("gear bar hook skipped: \(sel) not own method")
            return
        }
        let original = method_getImplementation(method)
        // Exact signatures per selector: a block with
        // an extra arg slot reads undefined registers.
        if sel == Selector(("setEditing:animated:")) {
            typealias Fn = @convention(c)
                (NSObject, Selector, Bool, Bool) -> Void
            let block: @convention(block)
                (NSObject, Bool, Bool) -> Void = { obj, a, b in
                unsafeBitCast(original, to: Fn.self)(obj, sel, a, b)
                LCSetGoCapsuleController.shared
                    .gearHookFired(obj, why: "\(sel)")
            }
            method_setImplementation(
                method, imp_implementationWithBlock(block))
        } else {
            typealias Fn = @convention(c)
                (NSObject, Selector, Bool) -> Void
            let block: @convention(block)
                (NSObject, Bool) -> Void = { obj, a in
                unsafeBitCast(original, to: Fn.self)(obj, sel, a)
                LCSetGoCapsuleController.shared
                    .gearHookFired(obj, why: "\(sel)")
            }
            method_setImplementation(
                method, imp_implementationWithBlock(block))
        }
        lcSetGoLog("gear bar hook installed \(sel)")
    }

    private func gearHookFired(_ obj: NSObject, why: String) {
        guard let vc = obj as? UIViewController,
              NSStringFromClass(type(of: vc))
                .hasSuffix("LCAppListViewController")
        else { return }
        gearInBar = swapHelpForGear(in: vc, why: why)
        applyWallpaper(in: vc)
        syncCapsule()
    }

    /// 1.28.18 (Jonny): standalone replaces the
    /// 「？」 help item with the Set gear as before.
    /// Two-in-one keeps the SideStore icon tappable
    /// and appends the gear to its right, so the
    /// system capsule widens to hold +, SS, gear.
    /// Returns true when the gear is in the bar (or
    /// the host is editing, when left items are nil
    /// and the gear returns with the toolbar).
    @discardableResult
    private func swapHelpForGear(
        in appList: UIViewController, why: String
    ) -> Bool {
        if appList.isEditing {
            logGearPlacement("editing (gear returns with toolbar)")
            return true
        }
        guard var items = appList.navigationItem
                .leftBarButtonItems, !items.isEmpty,
              let last = items.last else {
            logGearPlacement("fallback: no left bar items why=\(why)")
            return false
        }
        // Already placed (standalone replaced ?, or
        // two-in-one gear appended right of SS):
        // never append a second gear on tick/hook.
        if let gear = items.first(where: {
            $0.accessibilityLabel == "LCSetGo 设置"
        }) {
            syncGearMenu(gear)
            logGearPlacement("in bar (already) why=\(why)")
            return true
        }
        // Two-in-one detection: SideStore framework
        // in the host bundle (upstream LCBootstrap
        // checks Frameworks/SideStoreApp.framework),
        // or per upstream toolbar the last left item
        // is the SideStore customView instead of ?.
        let sideStore = sideStorePresent()
            || last.customView != nil
        if sideStore {
            // Keep SS exactly as upstream built it
            // (customView + its tap action untouched);
            // gear goes immediately to its right.
            // A third left item widens the iOS 26
            // grouped capsule; older iOS just shows
            // the extra icon beside SS.
            items.append(makeGearItem())
            appList.navigationItem.leftBarButtonItems = items
            logGearPlacement(
                "two-in-one gear right of SideStore "
                + "items=\(items.count) why=\(why)")
            return true
        }
        // Standalone: last left item is the ?
        // (plain image item). Menu / no image =
        // not the ?, fail closed to old capsule.
        guard last.menu == nil, last.image != nil else {
            logGearPlacement(
                "fallback: last left item not help "
                + "menu=\(last.menu != nil) "
                + "label=\(last.accessibilityLabel ?? "nil") why=\(why)")
            return false
        }
        items[items.count - 1] = makeGearItem()
        appList.navigationItem.leftBarButtonItems = items
        logGearPlacement(
            "standalone replaced help image=\(last.image?.description ?? "nil") why=\(why)")
        return true
    }

    private func makeGearItem() -> UIBarButtonItem {
        let gear = UIBarButtonItem(
            image: UIImage(systemName: "gearshape.fill"),
            primaryAction: UIAction(title: "LCSetGo 设置") {
                [weak self] _ in self?.openPanel()
            })
        gear.accessibilityLabel = "LCSetGo 设置"
        // Tap opens panel, long-press wallpaper menu.
        gear.menu = makeWallpaperMenu()
        wallpaperMenuHas = hasWallpaper
        return gear
    }

    /// Built-in SideStore (two-in-one) present?
    /// Same paths upstream LCBootstrap checks,
    /// plus the shared-bundle ../../ variant.
    private func sideStorePresent() -> Bool {
        let fm = FileManager.default
        let bundle = Bundle.main.bundleURL
        let candidates = [
            "Frameworks/SideStoreApp.framework",
            "Frameworks/SideStoreSupport.framework",
            "../../Frameworks/SideStoreApp.framework",
            "../../Frameworks/SideStoreSupport.framework",
        ]
        return candidates.contains {
            fm.fileExists(atPath:
                bundle.appendingPathComponent($0).path)
        }
    }

    private func logGearPlacement(_ state: String) {
        // Log transitions only, not every tick/hook.
        let key = state.split(separator: " ")
            .prefix(2).joined(separator: " ")
            + (state.contains("already") ? " already" : "")
        guard key != lastGearPlacementLog else { return }
        lastGearPlacementLog = key
        lcSetGoLog("gear placement \(state)")
    }

    // MARK: Running dot + version (1.16.0)
    //
    // Visible LCAppIconCells only, matched by the
    // name label (cell configure/model are Swift-
    // only upstream). Dot: green, white border, at
    // the icon's top-left corner (Jonny: 左侧).
    // Version: small gray label under the name,
    // inside the cell's caption band (icon + 36pt
    // row: name at +5 h18, version at +21 h12).
    // Reused cells keep our subviews; every tick
    // re-asserts text/visibility, so reuse and
    // app close both clear correctly.

    private static let versionLabelTag = 9101
    private static let runningDotTag = 9102

    private func decorateAppGrid(in appList: UIViewController) {
        // 1.28.31: cells=0 with correct runningNames
        // (Jonny addon.log, since 2026-12-31 night).
        // Old chain had three brittle links: first
        // UICollectionView only (DFS order), class
        // name suffix LCAppIconCell, and label/icon
        // as direct contentView subviews. Any host
        // hierarchy/class change zeroes decor
        // (dot AND version both gone in screenshot).
        // Now: scan every collection, every visible
        // cell of icon-cell size, match by structure
        // (recursive label + square icon) in
        // decorateCell. Diagnostics in the log line
        // (collections/visible/classes) pin the
        // next failure without another guess round.
        var collections: [UICollectionView] = []
        func collect(_ view: UIView) {
            if let c = view as? UICollectionView {
                collections.append(c)
            }
            for sub in view.subviews { collect(sub) }
        }
        collect(appList.view)
        guard !collections.isEmpty else { return }
        let showDot = LCSetGoGridDecor.dotEnabled
        let showVersion = LCSetGoGridDecor.versionEnabled
        let running = LCSetGoQuickDock.runningNames
        var decorated = 0
        var dotted = 0
        var versioned = 0
        var visibleTotal = 0
        var classNames = Set<String>()
        var primary: UICollectionView?
        var primaryDecorated = -1
        for collection in collections {
            var here = 0
            for cell in collection.visibleCells {
                visibleTotal += 1
                let cls = NSStringFromClass(type(of: cell))
                classNames.insert(
                    cls.split(separator: ".").last
                        .map(String.init) ?? cls)
                // Icon-cell size gate keeps headers/
                // search/other grids out.
                guard cell.bounds.width >= 50,
                      cell.bounds.width <= 140,
                      cell.bounds.height >= 60,
                      cell.bounds.height <= 170
                else { continue }
                guard let result = decorateCell(
                    cell, showDot: showDot,
                    showVersion: showVersion,
                    running: running, cachedOnly: false)
                else { continue }
                decorated += 1
                here += 1
                if result.dotted { dotted += 1 }
                if result.versioned { versioned += 1 }
            }
            if here > primaryDecorated {
                primaryDecorated = here
                primary = collection
            }
        }
        let state = "cells=\(decorated) running=\(dotted) "
            + "versioned=\(versioned) dotSwitch=\(showDot) "
            + "versionSwitch=\(showVersion) "
            + "collections=\(collections.count) "
            + "visible=\(visibleTotal) "
            + "classes=\(classNames.sorted()) "
            + "runningNames=\(running.sorted())"
        if state != lastGridDecorLog {
            lastGridDecorLog = state
            lcSetGoLog("app grid decor \(state)")
        }
        if let primary {
            styleAppCountFooter(in: primary)
            attachRelockTap(to: primary)
        }
        if let unlocked = LCSetGoHiddenApps.isUnlocked,
           unlocked != lastUnlockedForDecor {
            let first = lastUnlockedForDecor == nil
            lastUnlockedForDecor = unlocked
            if !first { scheduleDecorBurst() }
        }
    }


    /// 1.26.0 (Jonny): 「共N个App」counter footer
    /// follows the app-name caption logic —
    /// wallpaper mode white + strong shadow
    /// (alpha 0.65, layer radius 2) in both
    /// appearances; off wallpaper back to stock
    /// secondaryLabel, no shadow. The counter is
    /// the grid's section-footer LCAppGridLabel
    /// (upstream configure header:false sets
    /// secondaryLabel/center); its label may also
    /// carry tip lines, styled together. Found by
    /// runtime traversal every tick, change-only,
    /// fail-closed when absent (scrolled off /
    /// host shape changed = no-op, never crash).
    /// Host configure() resets the color on
    /// display(), the tick re-asserts.
    private var lastCountFooterLog = ""

    private func styleAppCountFooter(
        in collection: UICollectionView
    ) {
        let onWallpaper = wallpaperApplied
        let captionShadow = UIColor.black
            .withAlphaComponent(0.65)
        var styled = 0
        for footer in collection.visibleSupplementaryViews(
            ofKind: UICollectionView.elementKindSectionFooter)
        where NSStringFromClass(type(of: footer))
            .hasSuffix("LCAppGridLabel") {
            guard let label = footer.subviews
                    .compactMap({ $0 as? UILabel })
                    .first(where: {
                        !($0.text ?? "").isEmpty
                    })
            else { continue }
            styled += 1
            if onWallpaper {
                if label.textColor != .white {
                    label.textColor = .white
                }
                if label.shadowColor != captionShadow {
                    label.shadowColor = captionShadow
                }
                let offset = CGSize(width: 0, height: 1)
                if label.shadowOffset != offset {
                    label.shadowOffset = offset
                }
                if label.layer.shadowRadius != 2 {
                    label.layer.shadowColor =
                        UIColor.black.cgColor
                    label.layer.shadowOpacity = 0.65
                    label.layer.shadowRadius = 2
                    label.layer.shadowOffset = offset
                    label.layer.masksToBounds = false
                }
            } else if label.shadowColor != nil
                        || label.layer.shadowRadius != 0 {
                label.textColor = .secondaryLabel
                label.shadowColor = nil
                label.layer.shadowOpacity = 0
                label.layer.shadowRadius = 0
            }
        }
        let state = "found=\(styled) "
            + "wallpaper=\(onWallpaper)"
        if state != lastCountFooterLog {
            lastCountFooterLog = state
            lcSetGoLog("app count footer \(state)")
        }
    }

    /// Single-cell decoration, shared by the tick
    /// and the layoutSubviews hook (1.19.1).
    /// Returns nil when the cell doesn't look like
    /// a configured app cell (fail-closed).
    @discardableResult
    private func decorateCell(
        _ cell: UICollectionViewCell,
        showDot: Bool, showVersion: Bool,
        running: Set<String>, cachedOnly: Bool
    ) -> (dotted: Bool, versioned: Bool)? {
        let content = cell.contentView
        // 1.28.31: recursive structure match (host
        // may nest label/icon below contentView).
        var labels: [UILabel] = []
        var images: [UIImageView] = []
        func scan(_ view: UIView, _ depth: Int) {
            guard depth <= 6 else { return }
            for sub in view.subviews {
                if sub.tag == Self.versionLabelTag
                    || sub.tag == Self.runningDotTag {
                    continue
                }
                if let label = sub as? UILabel,
                   !(label.text ?? "").isEmpty {
                    labels.append(label)
                }
                if let image = sub as? UIImageView {
                    images.append(image)
                }
                scan(sub, depth + 1)
            }
        }
        scan(content, 0)
        guard let icon = images
                .filter({
                    $0.bounds.width > 20
                        && $0.bounds.height > 20
                        && abs($0.bounds.width
                               - $0.bounds.height)
                            < $0.bounds.width * 0.4
                })
                .max(by: {
                    $0.bounds.width * $0.bounds.height
                        < $1.bounds.width * $1.bounds.height
                }),
              let nameLabel = labels
                .filter({ $0.bounds.width > 24 })
                .max(by: {
                    let a = running.contains($0.text ?? "")
                    let b = running.contains($1.text ?? "")
                    if a != b { return !a }
                    return $0.font.pointSize
                        < $1.font.pointSize
                }),
              let name = nameLabel.text
        else { return nil }
        // Icon rect in content coordinates (icon
        // may be nested now).
        let iconRect = icon.convert(icon.bounds, to: content)
        installReuseClearHook(on: type(of: cell))
        installCellLayoutHook(on: type(of: cell))
        // 1.19.0: no implicit layer animation
        // while the host batch-updates show/hide.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        // Dedupe: a reused cell must never carry
        // two of our labels/dots (ghost overlap).
        for tag in [Self.versionLabelTag,
                    Self.runningDotTag] {
            let tagged = content.subviews.filter {
                $0.tag == tag
            }
            for extra in tagged.dropFirst() {
                extra.removeFromSuperview()
            }
        }

        // 1.25.0 续11 (Jonny): wallpaper mode
        // caption readability. Name fixed white
        // + shadow in both appearances (light-mode
        // black names vanish on dark wallpaper
        // areas); version white 0.8 + shadow.
        // Non-wallpaper: name untouched unless our
        // shadow is present (wallpaper removed /
        // reused cell), then restore host .label.
        // Re-asserted every decorateCell (tick +
        // layout hook), change-only, fail-closed
        // via wallpaperApplied (actually applied,
        // not just file present).
        let onWallpaper = wallpaperApplied
        // 续12: stronger shadow so white captions
        // stay readable on light wallpaper areas.
        let captionShadow = UIColor.black
            .withAlphaComponent(0.65)
        if onWallpaper {
            if nameLabel.textColor != .white {
                nameLabel.textColor = .white
            }
            if nameLabel.shadowColor != captionShadow {
                nameLabel.shadowColor = captionShadow
            }
            let offset = CGSize(width: 0, height: 1)
            if nameLabel.shadowOffset != offset {
                nameLabel.shadowOffset = offset
            }
            // 续13 (Jonny): semibold too heavy,
            // back to stock regular weight; the
            // stronger shadow alone carries it.
            let regular = UIFont.systemFont(
                ofSize: nameLabel.font.pointSize)
            if nameLabel.font != regular {
                nameLabel.font = regular
            }
            if nameLabel.layer.shadowRadius != 2 {
                nameLabel.layer.shadowColor =
                    UIColor.black.cgColor
                nameLabel.layer.shadowOpacity = 0.65
                nameLabel.layer.shadowRadius = 2
                nameLabel.layer.shadowOffset = offset
                nameLabel.layer.masksToBounds = false
            }
        } else if nameLabel.shadowColor != nil {
            nameLabel.textColor = .label
            nameLabel.shadowColor = nil
            nameLabel.font = .systemFont(
                ofSize: nameLabel.font.pointSize)
            nameLabel.layer.shadowOpacity = 0
            nameLabel.layer.shadowRadius = 0
        }

        // Version under the name.
        let versionLabel: UILabel
        if let existing = content.viewWithTag(
            Self.versionLabelTag) as? UILabel {
            versionLabel = existing
        } else {
            versionLabel = UILabel()
            versionLabel.tag = Self.versionLabelTag
            versionLabel.textAlignment = .center
            versionLabel.font = .systemFont(ofSize: 10)
            versionLabel.textColor = .secondaryLabel
            versionLabel.adjustsFontSizeToFitWidth = true
            versionLabel.minimumScaleFactor = 0.8
            versionLabel.isUserInteractionEnabled = false
            content.addSubview(versionLabel)
        }
        let versionFrame = CGRect(
            x: 1, y: iconRect.maxY + 21,
            width: content.bounds.width - 2, height: 12)
        if versionLabel.frame != versionFrame {
            versionLabel.frame = versionFrame
        }
        // Change-only mutation (1.19.0): setting
        // the same text/visibility every tick
        // redraws mid host-animation = flicker.
        let wantedText = showVersion
            ? versionForApp(named: name,
                          cachedOnly: cachedOnly) : nil
        if versionLabel.text != wantedText {
            versionLabel.text = wantedText
        }
        // 1.25.0 续11: version caption follows
        // the name (white 0.8 + shadow on
        // wallpaper, stock secondaryLabel off).
        let wantedVersionColor: UIColor = onWallpaper
            ? UIColor.white.withAlphaComponent(0.8)
            : .secondaryLabel
        if versionLabel.textColor != wantedVersionColor {
            versionLabel.textColor = wantedVersionColor
        }
        let wantedVersionShadow: UIColor? = onWallpaper
            ? captionShadow : nil
        if versionLabel.shadowColor != wantedVersionShadow {
            versionLabel.shadowColor = wantedVersionShadow
        }
        if onWallpaper {
            let offset = CGSize(width: 0, height: 1)
            if versionLabel.shadowOffset != offset {
                versionLabel.shadowOffset = offset
            }
            if versionLabel.layer.shadowRadius != 2 {
                versionLabel.layer.shadowColor =
                    UIColor.black.cgColor
                versionLabel.layer.shadowOpacity = 0.65
                versionLabel.layer.shadowRadius = 2
                versionLabel.layer.shadowOffset = offset
                versionLabel.layer.masksToBounds = false
            }
        } else if versionLabel.layer.shadowRadius != 0 {
            versionLabel.layer.shadowOpacity = 0
            versionLabel.layer.shadowRadius = 0
        }
        let versionHidden = wantedText == nil
        if versionLabel.isHidden != versionHidden {
            versionLabel.isHidden = versionHidden
        }

        // Running dot, icon top-left.
        let dot: UIView
        if let existing = content.viewWithTag(
            Self.runningDotTag) {
            dot = existing
        } else {
            dot = UIView()
            dot.tag = Self.runningDotTag
            dot.backgroundColor = .systemGreen
            dot.layer.borderColor = UIColor.white.cgColor
            dot.layer.borderWidth = 2.5
            dot.layer.cornerRadius = 9
            dot.isUserInteractionEnabled = false
            content.addSubview(dot)
        }
        // 18pt (1.5x), center on the icon's
        // top-left rounded corner (min + 5),
        // tucked in instead of floating out.
        let dotFrame = CGRect(
            x: iconRect.minX - 4, y: iconRect.minY - 4,
            width: 18, height: 18)
        if dot.frame != dotFrame { dot.frame = dotFrame }
        let dotHidden = !showDot || !running.contains(name)
        if dot.isHidden != dotHidden {
            dot.isHidden = dotHidden
        }
        if content.subviews.last !== dot {
            content.bringSubviewToFront(versionLabel)
            content.bringSubviewToFront(dot)
        }
        return (dotted: !dot.isHidden,
                versioned: !versionHidden)
    }

    private var lastUnlockedForDecor: Bool?
    private var reuseHookInstalled = false

    /// 1.19.0: reused cells must not show the
    /// previous app's version/dot for up to a tick
    /// (ghost text on show/hide). Hook the cell's
    /// OWN prepareForReuse (upstream overrides it;
    /// subclass-only, never the parent — 1.8.2
    /// lesson), clear our tagged subviews after
    /// the original runs. Fail-closed: any miss
    /// leaves stock behavior.
    private func installReuseClearHook(on cls: AnyClass) {
        guard !reuseHookInstalled else { return }
        reuseHookInstalled = true
        let sel = #selector(
            UICollectionViewCell.prepareForReuse)
        guard let method = class_getInstanceMethod(
            cls, sel) else {
            lcSetGoLog("grid reuse hook skipped: "
                + "prepareForReuse not found")
            return
        }
        var count: UInt32 = 0
        let methods = class_copyMethodList(cls, &count)
        var own = false
        if let methods {
            for i in 0..<Int(count)
            where method_getName(methods[i]) == sel {
                own = true
            }
            free(methods)
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c)
            (NSObject, Selector) -> Void
        let versionTag = Self.versionLabelTag
        let dotTag = Self.runningDotTag
        let block: @convention(block) (NSObject) -> Void = { obj in
            unsafeBitCast(original, to: Fn.self)(obj, sel)
            guard let cell = obj as? UICollectionViewCell
            else { return }
            for sub in cell.contentView.subviews
            where sub.tag == versionTag
                || sub.tag == dotTag {
                (sub as? UILabel)?.text = nil
                sub.isHidden = true
            }
        }
        let imp = imp_implementationWithBlock(block)
        if own {
            method_setImplementation(method, imp)
            lcSetGoLog("grid reuse hook installed "
                + "(own prepareForReuse)")
        } else if class_addMethod(
            cls, sel, imp,
            method_getTypeEncoding(method)) {
            lcSetGoLog("grid reuse hook added to subclass")
        } else {
            lcSetGoLog("grid reuse hook skipped (add failed)")
        }
    }


    private var layoutHookInstalled = false
    private var inLayoutDecor = false

    /// 1.19.1: synchronous decoration in the
    /// cell's OWN layoutSubviews (upstream
    /// overrides it; subclass-only, fail-closed,
    /// same pattern as prepareForReuse). Runs
    /// after host configure + host layout, before
    /// the cell's first render after reloadData,
    /// so the version never blanks/pops on
    /// show/hide. Change-only mutation inside
    /// decorateCell keeps repeat layouts cheap;
    /// reentrancy guard for safety.
    private func installCellLayoutHook(on cls: AnyClass) {
        guard !layoutHookInstalled else { return }
        layoutHookInstalled = true
        let sel = #selector(UIView.layoutSubviews)
        guard let method = class_getInstanceMethod(
            cls, sel) else {
            lcSetGoLog("grid layout hook skipped: "
                + "layoutSubviews not found")
            return
        }
        var count: UInt32 = 0
        let methods = class_copyMethodList(cls, &count)
        var own = false
        if let methods {
            for i in 0..<Int(count)
            where method_getName(methods[i]) == sel {
                own = true
            }
            free(methods)
        }
        guard own else {
            lcSetGoLog("grid layout hook skipped: "
                + "not own layoutSubviews")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c)
            (NSObject, Selector) -> Void
        let block: @convention(block) (NSObject) -> Void = {
            [weak self] obj in
            unsafeBitCast(original, to: Fn.self)(obj, sel)
            guard let self, !self.inLayoutDecor,
                  let cell = obj as? UICollectionViewCell,
                  cell.window != nil
            else { return }
            self.inLayoutDecor = true
            defer { self.inLayoutDecor = false }
            self.decorateCell(
                cell,
                showDot: LCSetGoGridDecor.dotEnabled,
                showVersion: LCSetGoGridDecor.versionEnabled,
                running: LCSetGoQuickDock.runningNames,
                cachedOnly: true)
        }
        method_setImplementation(
            method, imp_implementationWithBlock(block))
        lcSetGoLog("grid layout hook installed "
            + "(own layoutSubviews)")
    }

    private func scheduleDecorBurst() {
        for delay in [0.05, 0.2, 0.45] {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + delay
            ) { [weak self] in
                guard let self, let appList = self.appListVC,
                      appList.isViewLoaded,
                      appList.view.window != nil
                else { return }
                self.decorateAppGrid(in: appList)
            }
        }
    }

    // MARK: Re-hide hidden apps (1.18.0, 5 taps 1.19.0)
    //
    // Five taps on blank App-page area toggles:
    // locked -> FaceID unlock (upstream
    // authenticateUser equivalent), unlocked ->
    // re-hide. Footer triple-tap while unlocked
    // also re-hides; while locked it stays the
    // stock unlock, untouched.
    // Blank = upstream's own background判定
    // (LCAppGrid gesture delegate): touch view is
    // not LCAppGridLabel and no item at the point,
    // so icon taps never count and the footer is
    // only counted by its own recognizer, never
    // twice. Scroll drags fail the tap recognizer
    // (and we never recognize simultaneously with
    // a pan). Footer taps while locked reset the
    // counter, so the stock unlock sequence never
    // counts toward re-hide; blank unlock taps
    // are consumed by the unlock itself (counter
    // resets at 5, FaceID async), so showing can
    // never immediately re-hide.

    private func attachRelockTap(to collection: UICollectionView) {
        // 1.18.2: attach unconditionally. 1.18.1
        // gated on the symbol route's isUnlocked,
        // which was always nil on device, so no
        // recognizer ever attached. Tap handler
        // fail-closes + logs if the interface is
        // missing.
        LCSetGoHiddenApps.hostViewController = appListVC
        LCSetGoHiddenApps.logDiagnosticIfNeeded()
        if LCSetGoHiddenApps.isUnlocked == nil,
           !relockUnavailableLogged {
            relockUnavailableLogged = true
            lcSetGoLog("hidden interface unavailable: "
                + "model/isHiddenAppUnlocked not found "
                + "(recognizers still attached)")
        }
        for footer in collection.visibleSupplementaryViews(
            ofKind: UICollectionView.elementKindSectionFooter)
        where NSStringFromClass(type(of: footer))
            .hasSuffix("LCAppGridLabel") {
            // 1.19.0: raise the stock footer tap
            // recognizer 3 -> 5 (Jonny: 3下隐私性
            // 不高), else footer unlock fires at 3
            // before our 5-count. It is the only
            // stock tap recognizer on the label.
            for recognizer in footer.gestureRecognizers ?? [] {
                guard let stock = recognizer
                        as? UITapGestureRecognizer,
                      stock.name != "LCSetGoRelockTap",
                      stock.numberOfTapsRequired == 3
                else { continue }
                stock.numberOfTapsRequired = 5
                lcSetGoLog("hidden stock footer tap "
                    + "raised 3 -> 5")
            }
            let already = footer.gestureRecognizers?.contains {
                $0.name == "LCSetGoRelockTap"
            } ?? false
            LCSetGoHiddenApps.footerView = footer
            guard !already else { continue }
            let tap = UITapGestureRecognizer(
                target: self, action: #selector(relockTapFired(_:)))
            tap.name = "LCSetGoRelockTap"
            tap.numberOfTapsRequired = 1
            tap.cancelsTouchesInView = false
            tap.delegate = self
            footer.isUserInteractionEnabled = true
            footer.addGestureRecognizer(tap)
            LCSetGoHiddenApps.footerView = footer
            lcSetGoLog("hidden relock tap attached to footer")
        }
        // 1.23.0: 「隐藏」 button on the hidden
        // section header (Jonny: 在隐藏App右侧加个
        // 「隐藏」，随隐藏App出现，点击等同连点5下
        // 空白). Upstream header = section 1's
        // LCAppGridLabel supplementary, configure
        // header:true sets interaction off; tick
        // re-asserts ours. Shown only while
        // unlocked (locked skeleton header gets no
        // button). Fail-closed: unknown header
        // shape = no button, 5-tap path untouched.
        syncHideButton(in: collection)
        // Blank-area triple-tap (1.18.1): one
        // single-tap recognizer on the collection
        // (it fills the App page), blank判定 in
        // shouldReceive below, fail-closed.
        let blankAttached = collection.gestureRecognizers?
            .contains { $0.name == "LCSetGoRelockBlankTap" }
            ?? false
        if !blankAttached {
            let tap = UITapGestureRecognizer(
                target: self, action: #selector(relockTapFired(_:)))
            tap.name = "LCSetGoRelockBlankTap"
            tap.numberOfTapsRequired = 1
            tap.cancelsTouchesInView = false
            tap.delegate = self
            collection.addGestureRecognizer(tap)
            lcSetGoLog("hidden relock blank tap attached")
        }
    }

    private static let hideButtonTag = 9103
    private var hideButtonLogged = false

    private func syncHideButton(
        in collection: UICollectionView
    ) {
        let unlocked = LCSetGoHiddenApps.isUnlocked == true
        for header in collection.visibleSupplementaryViews(
            ofKind: UICollectionView.elementKindSectionHeader)
        where NSStringFromClass(type(of: header))
            .hasSuffix("LCAppGridLabel") {
            // Title label must be present (upstream
            // shape); otherwise fail closed.
            guard header.subviews.contains(where: {
                $0 is UILabel
            }) else { continue }
            var button = header.viewWithTag(
                Self.hideButtonTag) as? UIButton
            // Dedupe tagged duplicates (reuse).
            for sub in header.subviews
            where sub.tag == Self.hideButtonTag
                && sub !== button {
                sub.removeFromSuperview()
            }
            if button == nil {
                let b = UIButton(type: .system)
                b.tag = Self.hideButtonTag
                b.setTitle("隐藏", for: .normal)
                b.titleLabel?.font = .preferredFont(
                    forTextStyle: .headline)
                b.titleLabel?.adjustsFontForContentSizeCategory
                    = true
                b.setTitleColor(.systemRed, for: .normal)
                b.accessibilityLabel = "隐藏"
                b.translatesAutoresizingMaskIntoConstraints
                    = false
                b.addTarget(
                    self, action: #selector(hideButtonTapped),
                    for: .touchUpInside)
                header.addSubview(b)
                NSLayoutConstraint.activate([
                    b.trailingAnchor.constraint(
                        equalTo: header.trailingAnchor,
                        constant: -16),
                    b.centerYAnchor.constraint(
                        equalTo: header.centerYAnchor),
                    b.heightAnchor.constraint(
                        greaterThanOrEqualToConstant: 44),
                    b.widthAnchor.constraint(
                        greaterThanOrEqualToConstant: 56),
                ])
                button = b
                if !hideButtonLogged {
                    hideButtonLogged = true
                    lcSetGoLog("hidden hide button attached "
                        + "to section header")
                }
            }
            guard let button else { continue }
            // configure(header:true) turns interaction
            // off on every dequeue; re-assert while
            // unlocked, restore stock when locked.
            header.isUserInteractionEnabled = unlocked
            if button.isHidden == unlocked {
                button.isHidden = !unlocked
            }
            if unlocked, header.subviews.last !== button {
                header.bringSubviewToFront(button)
            }
        }
    }

    private func isHideButtonTouch(_ view: UIView) -> Bool {
        var current: UIView? = view
        while let v = current {
            if v.tag == Self.hideButtonTag { return true }
            if v is UICollectionView { return false }
            current = v.superview
        }
        return false
    }

    @objc private func hideButtonTapped() {
        LCSetGoHiddenApps.hostViewController = appListVC
        relockTapCount = 0
        guard LCSetGoHiddenApps.isUnlocked == true else {
            lcSetGoLog("hidden hide button ignored: "
                + "not unlocked")
            return
        }
        scheduleDecorBurst()
        if LCSetGoHiddenApps.relock() {
            lcSetGoLog("hidden apps re-hidden (hide button)")
        } else {
            lcSetGoLog("hidden relock failed: "
                + "setter missing (hide button)")
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard gestureRecognizer.name
                == "LCSetGoRelockBlankTap" else {
            return true
        }
        // Blank only, upstream判定: not the footer
        // label (its own recognizer counts it) and
        // no cell under the touch (icon taps and
        // skeleton slots never count). Anything
        // unrecognized fails closed.
        guard let collection = gestureRecognizer.view
                as? UICollectionView,
              let touchView = touch.view,
              !NSStringFromClass(type(of: touchView))
                .hasSuffix("LCAppGridLabel"),
              // 1.23.0: the 「隐藏」 button re-hides
              // itself; its tap must not seed the
              // blank counter toward the next unlock.
              !isHideButtonTouch(touchView)
        else { return false }
        return collection.indexPathForItem(
            at: touch.location(in: collection)) == nil
    }

    @objc private func relockTapFired(
        _ sender: UITapGestureRecognizer
    ) {
        LCSetGoHiddenApps.hostViewController = appListVC
        guard let unlocked
                = LCSetGoHiddenApps.isUnlocked else {
            relockTapCount = 0
            lcSetGoLog("hidden toggle tap ignored: "
                + "isUnlocked unavailable")
            return
        }
        let blank = sender.name
            == "LCSetGoRelockBlankTap"
        // Footer while locked: stock triple-tap
        // unlocks, we only reset — never a second
        // FaceID from us. Blank taps count in both
        // states (toggle), footer taps count only
        // while unlocked (re-hide).
        guard blank || unlocked else {
            relockTapCount = 0
            return
        }
        let now = Date()
        if now.timeIntervalSince(relockLastTapAt) > 0.8 {
            relockTapCount = 0
        }
        relockTapCount += 1
        relockLastTapAt = now
        lcSetGoLog("hidden toggle tap "
            + "\(relockTapCount)/5 "
            + "state=\(unlocked ? "unlocked" : "locked") "
            + "src=\(blank ? "blank" : "footer")")
        guard relockTapCount >= 5 else { return }
        relockTapCount = 0
        scheduleDecorBurst()
        if unlocked {
            if LCSetGoHiddenApps.relock() {
                lcSetGoLog("hidden apps re-hidden (5 taps)")
            } else {
                lcSetGoLog("hidden relock failed: "
                    + "setter missing")
            }
        } else {
            LCSetGoHiddenApps.unlock()
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        // Coexist with the host footer's own
        // triple-tap unlock recognizer and its
        // background tap/hold, but never with a
        // pan: scrolling must not count as taps.
        let ours = gestureRecognizer.name
                == "LCSetGoRelockTap"
            || gestureRecognizer.name
                == "LCSetGoRelockBlankTap"
            || other.name == "LCSetGoRelockTap"
            || other.name == "LCSetGoRelockBlankTap"
        guard ours else { return false }
        return !(gestureRecognizer
                    is UIPanGestureRecognizer)
            && !(other is UIPanGestureRecognizer)
    }

    /// Version by display name, scanned from the
    /// installed .app Info.plists (LCAppInfo's own
    /// keys), rescanned at most every 15s (a fresh
    /// install's version appears within that).
    /// Duplicate names with differing versions are
    /// ambiguous: no version rather than a wrong one.
    private func versionForApp(
        named name: String, cachedOnly: Bool = false
    ) -> String? {
        // Layout path (1.19.1) never scans plists;
        // the tick keeps the cache fresh. Empty
        // cache (first layout before any tick)
        // scans once so versions aren't blank.
        if !cachedOnly || versionByName.isEmpty,
           Date().timeIntervalSince(versionScanAt) > 15 {
            scanAppVersions()
        }
        return versionByName[name]
    }

    private func scanAppVersions() {
        versionScanAt = Date()
        let fm = FileManager.default
        var roots: [URL] = []
        if let docs = fm.urls(
            for: .documentDirectory, in: .userDomainMask).first {
            roots.append(docs.appending(path: "Applications"))
        }
        if let cls = NSClassFromString("LCSharedUtils") as? NSObject.Type,
           cls.responds(to: Selector(("appGroupID"))),
           let gid = cls.perform(Selector(("appGroupID")))?
               .takeUnretainedValue() as? String,
           let group = fm.containerURL(
               forSecurityApplicationGroupIdentifier: gid) {
            roots.append(group.appending(
                path: "LiveContainer/Applications"))
        }
        var map: [String: String] = [:]
        var ambiguous = Set<String>()
        for root in roots {
            guard let dirs = try? fm.contentsOfDirectory(
                atPath: root.path) else { continue }
            for dir in dirs where dir.hasSuffix(".app") {
                let plistURL = root.appending(path: dir)
                    .appending(path: "Info.plist")
                guard let info = NSDictionary(
                        contentsOf: plistURL) as? [String: Any],
                      let name = (info["CFBundleDisplayName"]
                          ?? info["CFBundleName"]
                          ?? info["CFBundleExecutable"]) as? String,
                      let version = (info["CFBundleShortVersionString"]
                          ?? info["CFBundleVersion"]) as? String,
                      !name.isEmpty, !version.isEmpty
                else { continue }
                if let existing = map[name], existing != version {
                    ambiguous.insert(name)
                } else {
                    map[name] = version
                }
            }
        }
        for name in ambiguous { map[name] = nil }
        versionByName = map
    }

    private func refresh() {
        LCSetGoTrafficLights.tick()
        LCSetGoQuickDock.tick()
        LCSetGoNewUI.tick()
        // 1.28.34: deck open = desktop hidden
        // behind opaque matte. The 0.7s refresh
        // below (gear swap, wallpaper, app-grid
        // decorate scanning every collection/cell
        // recursively) stole main-thread time
        // mid-swipe = periodic hitch (Jonny:
        // 滑动卡顿). Ticks above already stand
        // down for the deck; skip the rest until
        // it closes (next tick repaints desktop).
        if LCSetGoNewUI.switcherOpen { return }
        LCSetGoFixFileImport.enforceIfEnabled()
        LCSetGoMultitaskMode.enforceIfEnabled()
        guard selectedTab() == "apps",
              let appList = findAppListViewController(),
              appList.isViewLoaded, appList.view.window != nil,
              let navView = appList.navigationController?.view else {
            capsule?.isHidden = true
            return
        }
        appListVC = appList
        // 1.12.0 tick backstop for toolbar rebuilds
        // the hooks don't cover (installing spinner).
        gearInBar = swapHelpForGear(in: appList, why: "tick")
        syncAutoIconColor(in: appList)
        applyWallpaper(in: appList)
        decorateAppGrid(in: appList)
        // Fallback capsule lives in the navigation view.
        if hostView !== navView || capsule?.superview !== navView {
            attach(to: appList, navView: navView)
        }
        syncCapsule()
        maybeAutoCheckUpdate()
        presentPendingUpdateIfNeeded()
    }

    /// 1.11.0 (Jonny): auto-check on launch / entering
    /// the App page. 1.13.0: no 6-hour throttle (it
    /// swallowed same-evening releases) — once per
    /// launch, re-armed on foreground return after
    /// 10 minutes; failure retries after 2 minutes
    /// instead of waiting for the next launch.
    /// Silent when up to date.
    private func maybeAutoCheckUpdate() {
        guard !autoCheckInFlight, !autoCheckDoneThisLaunch,
              pendingUpdate == nil,
              Date() >= autoCheckNextAllowed else { return }
        autoCheckInFlight = true
        lcSetGoLog("auto update check starting")
        Task { @MainActor in
            defer { autoCheckInFlight = false }
            do {
                let (data, route) = try await LCSetGoPanelViewController.fetch(
                    api: LCSetGoInfo.apiVersionJSONURL,
                    github: LCSetGoInfo.githubVersionJSONURL,
                    raw: LCSetGoInfo.versionJSONURL)
                guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let remote = object["version"] as? String else {
                    lcSetGoLog("auto update check parse failed")
                    autoCheckNextAllowed = Date().addingTimeInterval(120)
                    return
                }
                autoCheckDoneThisLaunch = true
                UserDefaults.standard.set(
                    Date().timeIntervalSince1970,
                    forKey: "LCSetGoLastAutoUpdateCheck")
                let notes = object["notes"] as? String ?? ""
                lcSetGoLog("auto update check via=\(route) remote=\(remote) current=\(LCSetGoInfo.version)")
                if LCSetGoPanelViewController.isVersion(
                    remote, newerThan: LCSetGoInfo.version) {
                    if remote == dismissedUpdateVersion {
                        lcSetGoLog("auto update prompt suppressed (dismissed) version=\(remote)")
                    } else {
                        pendingUpdate = (remote, notes)
                        presentPendingUpdateIfNeeded()
                    }
                }
            } catch {
                lcSetGoLog("auto update check failed: \(error.localizedDescription)")
                autoCheckNextAllowed = Date().addingTimeInterval(120)
            }
        }
    }

    /// Pop the update alert only while the App page
    /// is frontmost (capsule visible, nothing else
    /// presented); otherwise keep it pending for the
    /// next refresh tick.
    private func presentPendingUpdateIfNeeded() {
        // Frontmost = App tab selected, App page in a
        // window, gear placed (in bar or fallback
        // capsule visible), nothing else presented.
        // (1.12.1: no scroll position involved.)
        let frontmost = gearInBar || (capsule.map {
                !$0.isHidden && $0.alpha > 0.5
            } ?? false)
        guard let pending = pendingUpdate else { return }
        let tab = selectedTab()
        let appList = appListVC
        guard tab == "apps",
              let appList,
              appList.isViewLoaded, appList.view.window != nil,
              appList.presentedViewController == nil,
              frontmost
        else {
            // 1.13.0 diagnostics: why the found update
            // is not popping yet (transition log only).
            let reason = "tab=\(tab ?? "nil") "
                + "appList=\(appList != nil) "
                + "inWindow=\(appList?.view.window != nil) "
                + "presented=\(appList?.presentedViewController != nil) "
                + "frontmost=\(frontmost)"
            if reason != lastPendingBlockLog {
                lastPendingBlockLog = reason
                lcSetGoLog("auto update prompt waiting version=\(pending.version) \(reason)")
            }
            return
        }
        lastPendingBlockLog = ""
        pendingUpdate = nil
        var message = "版本 \(pending.version)"
        if !pending.notes.isEmpty {
            message += "\n\n更新内容：\(pending.notes)"
        }
        let alert = UIAlertController(
            title: "LCSetGo 有新版本",
            message: message,
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "稍后", style: .cancel) { [weak self] _ in
            self?.dismissedUpdateVersion = pending.version
            lcSetGoLog("auto update prompt dismissed version=\(pending.version)")
        })
        alert.addAction(UIAlertAction(title: "安装更新", style: .default) { [weak self] _ in
            // The alert is still the presented VC here;
            // open the panel only after it dismisses or
            // openPanel's presented==nil guard drops it.
            appList.dismiss(animated: true) {
                self?.openPanel(autoInstall: pending)
            }
        })
        appList.present(alert, animated: true)
        lcSetGoLog("auto update prompt shown version=\(pending.version)")
    }

    /// The large title lives in the navigation bar, above the App
    /// page's safe area — anchoring to the page put the capsule
    /// over the first icon row (1.0.0). The capsule now lives in
    /// the navigation controller's view, centerY aligned with the
    /// large-title label so it sits on the same row as "App".
    private func attach(to appList: UIViewController, navView: UIView) {
        capsule?.removeFromSuperview()
        let capsule = makeCapsule()
        capsule.translatesAutoresizingMaskIntoConstraints = false
        navView.addSubview(capsule)
        NSLayoutConstraint.activate([
            capsule.centerYAnchor.constraint(
                equalTo: navView.topAnchor, constant: Self.baseCenterY),
            capsule.trailingAnchor.constraint(
                equalTo: navView.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            capsule.heightAnchor.constraint(equalToConstant: 36),
            capsule.widthAnchor.constraint(equalToConstant: 36),
        ])
        self.capsule = capsule
        hostView = navView
        lcSetGoLog("capsule attached to navigation view")
    }

    /// Fallback capsule visibility only: gear in the
    /// top-left bar hides it; otherwise it stays
    /// visible on the App page (1.12.1 removed the
    /// scroll-up fade).
    private func syncCapsule() {
        guard let capsule, let navView = hostView else { return }
        if gearInBar {
            capsule.alpha = 0
            capsule.isHidden = true
            capsule.isUserInteractionEnabled = false
            return
        }
        if navView.subviews.last !== capsule {
            navView.bringSubviewToFront(capsule)
        }
        capsule.transform = .identity
        capsule.alpha = 1
        capsule.isHidden = false
        capsule.isUserInteractionEnabled = true
    }

    private func makeCapsule() -> UIView {
        // Pure glass like LC's own top button groups (+ ? /
        // link grid): no background tint, no border, no shadow
        // (1.0.3). System glass on iOS 26+, plain ultra-thin
        // material without tint below that.
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            effect = glass
        } else {
            effect = UIBlurEffect(style: .systemUltraThinMaterial)
        }
        let blur = UIVisualEffectView(effect: effect)
        blur.layer.cornerRadius = 18
        blur.layer.cornerCurve = .continuous
        blur.clipsToBounds = true

        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "gearshape.fill")
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 9, bottom: 0, trailing: 9)
        config.baseForegroundColor = .label
        let button = UIButton(configuration: config)
        button.accessibilityLabel = "LCSetGo 设置"
        button.addAction(UIAction { [weak self] _ in self?.openPanel() },
                         for: .primaryActionTriggered)
        // 1.22.0: long-press wallpaper menu, same as
        // the in-bar gear (tap still opens panel).
        button.menu = makeWallpaperMenu()
        button.translatesAutoresizingMaskIntoConstraints = false
        blur.contentView.addSubview(button)
        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: blur.contentView.topAnchor),
            button.bottomAnchor.constraint(equalTo: blur.contentView.bottomAnchor),
            button.leadingAnchor.constraint(equalTo: blur.contentView.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: blur.contentView.trailingAnchor),
        ])
        return blur
    }

    // MARK: App-page wallpaper (1.22.0)

    private var wallpaperURL: URL? {
        FileManager.default.urls(
            for: .documentDirectory, in: .userDomainMask).first?
            .appending(path: "LCSetGo/wallpaper.jpg")
    }

    private var hasWallpaper: Bool {
        guard let url = wallpaperURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    private func loadWallpaperImage() -> UIImage? {
        if wallpaperCacheLoaded { return wallpaperImage }
        wallpaperCacheLoaded = true
        guard hasWallpaper, let url = wallpaperURL else {
            wallpaperImage = nil
            return nil
        }
        wallpaperImage = UIImage(contentsOfFile: url.path)
        if wallpaperImage == nil {
            lcSetGoLog("wallpaper decode failed, stock background")
        } else {
            lcSetGoLog("wallpaper loaded")
        }
        return wallpaperImage
    }

    private func findAppCollection(
        in appList: UIViewController
    ) -> UICollectionView? {
        func find(_ view: UIView) -> UICollectionView? {
            if let collection = view as? UICollectionView {
                return collection
            }
            for sub in view.subviews {
                if let found = find(sub) { return found }
            }
            return nil
        }
        guard appList.isViewLoaded else { return nil }
        return find(appList.view)
    }

    /// Upstream: LCAppGrid.collection fills the page,
    /// backgroundColor .systemBackground, no
    /// backgroundView. Ours goes in backgroundView:
    /// fixed behind cells, user interaction off, so
    /// taps/scroll/drag are untouched. No wallpaper
    /// (or any miss) restores stock exactly.
    private func applyWallpaper(in appList: UIViewController) {
        guard let collection = findAppCollection(in: appList)
        else { return }
        let tag = 9103
        if let image = loadWallpaperImage() {
            // 1.25.0 (Jonny): dark mode dims the
            // wallpaper 25% via black overlay, same
            // as ZC. Wallpaper mode only; tick +
            // gear hook re-apply on trait flips.
            let dimmed = collection.traitCollection
                .userInterfaceStyle == .dark
            if let current = collection.backgroundView
                    as? UIImageView,
               current.tag == tag, current.image === image {
                let overlay = current.viewWithTag(9104)
                let alpha: CGFloat = dimmed ? 0.25 : 0
                if let overlay, overlay.alpha != alpha {
                    UIView.animate(withDuration: 0.25) {
                        overlay.alpha = alpha
                    }
                }
                return
            }
            let view = UIImageView(image: image)
            view.tag = tag
            view.contentMode = .scaleAspectFill
            view.clipsToBounds = true
            view.isUserInteractionEnabled = false
            let overlay = UIView()
            overlay.tag = 9104
            overlay.backgroundColor = .black
            overlay.alpha = dimmed ? 0.25 : 0
            overlay.isUserInteractionEnabled = false
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            overlay.frame = view.bounds
            view.addSubview(overlay)
            collection.backgroundView = view
            collection.backgroundColor = .clear
            if !wallpaperApplied {
                wallpaperApplied = true
                lcSetGoLog("wallpaper applied")
            }
        } else if collection.backgroundView?.tag == tag {
            collection.backgroundView = nil
            collection.backgroundColor = .systemBackground
            wallpaperApplied = false
            lcSetGoLog("wallpaper removed, stock background")
        }
    }

    /// 1.25.0 (Jonny): 自动图标颜色, default on.
    /// Host picks light/dark icon variants from
    /// app-group defaults key darkModeIcon
    /// (manual toggle upstream); when on, mirror
    /// the system style into it. Fail-closed:
    /// no app group -> leave host untouched.
    private func syncAutoIconColor(
        in appList: UIViewController
    ) {
        guard LCSetGoGridDecor.autoIconEnabled,
              let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
              cls.responds(to: Selector(("appGroupID"))),
              let gid = cls.perform(Selector(("appGroupID")))?
                .takeUnretainedValue() as? String,
              let suite = UserDefaults(suiteName: gid)
        else { return }
        let dark = appList.traitCollection
            .userInterfaceStyle == .dark
        if suite.object(forKey: "darkModeIcon") == nil
            || suite.bool(forKey: "darkModeIcon") != dark {
            suite.set(dark, forKey: "darkModeIcon")
            lcSetGoLog("auto icon color dark=\(dark)")
        }
    }

    private func makeWallpaperMenu() -> UIMenu {
        let set = UIAction(
            title: "设置壁纸",
            image: UIImage(systemName: "photo")) {
            [weak self] _ in self?.presentWallpaperPicker()
        }
        var restoreAttrs: UIMenuElement.Attributes = []
        if !hasWallpaper { restoreAttrs.insert(.disabled) }
        let restore = UIAction(
            title: "默认壁纸",
            image: UIImage(systemName: "arrow.uturn.backward"),
            attributes: restoreAttrs) {
            [weak self] _ in self?.restoreWallpaper()
        }
        return UIMenu(children: [set, restore])
    }

    /// Rebuild the gear menu only when the
    /// has-wallpaper state flips (restore greyed
    /// until a wallpaper is set).
    private func syncGearMenu(_ gear: UIBarButtonItem) {
        guard wallpaperMenuHas != hasWallpaper else { return }
        gear.menu = makeWallpaperMenu()
        wallpaperMenuHas = hasWallpaper
    }

    private func refreshWallpaperMenus() {
        wallpaperMenuHas = nil
        if let capsule {
            func findButton(_ view: UIView) -> UIButton? {
                if let button = view as? UIButton { return button }
                for sub in view.subviews {
                    if let found = findButton(sub) { return found }
                }
                return nil
            }
            findButton(capsule)?.menu = makeWallpaperMenu()
        }
        refresh()
    }

    private func presentWallpaperPicker() {
        guard let appList = findAppListViewController(),
              appList.presentedViewController == nil else {
            lcSetGoLog("wallpaper picker skipped: page busy")
            return
        }
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        appList.present(picker, animated: true)
        lcSetGoLog("wallpaper picker opened")
    }

    func picker(
        _ picker: PHPickerViewController,
        didFinishPicking results: [PHPickerResult]
    ) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self)
        else { return }
        provider.loadObject(ofClass: UIImage.self) {
            [weak self] object, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let image = object as? UIImage {
                    self.saveWallpaper(image)
                } else {
                    lcSetGoLog("wallpaper pick load failed: "
                        + "\(error?.localizedDescription ?? "nil")")
                }
            }
        }
    }

    private func saveWallpaper(_ image: UIImage) {
        guard let url = wallpaperURL else { return }
        // Cap the long edge; full-res photos only
        // slow the background decode on launch.
        let maxEdge: CGFloat = 1800
        let size = image.size
        let scale = min(1, maxEdge / max(size.width, size.height))
        let target = CGSize(
            width: (size.width * scale).rounded(),
            height: (size.height * scale).rounded())
        let resized = UIGraphicsImageRenderer(size: target)
            .image { _ in
                image.draw(in: CGRect(origin: .zero, size: target))
            }
        guard let data = resized.jpegData(compressionQuality: 0.88)
        else {
            lcSetGoLog("wallpaper encode failed")
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            lcSetGoLog("wallpaper save failed: "
                + "\(error.localizedDescription)")
            return
        }
        wallpaperImage = resized
        wallpaperCacheLoaded = true
        lcSetGoLog("wallpaper saved bytes=\(data.count)")
        refreshWallpaperMenus()
    }

    private func restoreWallpaper() {
        guard let url = wallpaperURL, hasWallpaper else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            lcSetGoLog("wallpaper restore failed: "
                + "\(error.localizedDescription)")
            return
        }
        wallpaperImage = nil
        wallpaperCacheLoaded = true
        lcSetGoLog("wallpaper restored to default")
        refreshWallpaperMenus()
    }

    private func openPanel(
        autoInstall: (version: String, notes: String)? = nil
    ) {
        guard let appList = findAppListViewController(),
              appList.presentedViewController == nil else { return }
        let panel = LCSetGoPanelViewController()
        panel.pendingAutoInstall = autoInstall
        let nav = UINavigationController(rootViewController: panel)
        // 续10: stop patching pageSheet container
        // (iOS 26 floating inset, white right/bottom
        // persisted through 续9). Custom presentation:
        // full-width, bottom-flush frame we own,
        // top corners via own mask, drag detents.
        nav.modalPresentationStyle = .custom
        nav.transitioningDelegate =
            LCSetGoPanelTransitioning.shared
        appList.present(nav, animated: true)
        lcSetGoLog("panel opened")
    }
}

// MARK: - 退出无卷轴 (1.28.13, Jonny)
//
// Host curl: DecoratedAppSceneViewController
// appSceneVCAppDidExit: (manual close / skip
// terminated screen) runs
//   [UIView transitionWithView:self.view duration:0.4
//       options:TransitionCurlUp animations:^{
//           self.view.hidden = YES;
//       } completion:^{ removeFromSuperview }];
// Pre-hiding the guest view (1.28.9-1.28.12) does
// NOT stop it: transitionWithView snapshots the
// view and curls the snapshot even when the view
// is already hidden/alpha=0 -- Jonny's 1.28.12
// recording still showed the curl on exit.
// That transitionWithView call is the ONLY curl
// in LC upstream. So intercept the class method
// itself: a curl transition runs its animations +
// completion immediately, no snapshot, no curl,
// host cleanup (removeRunningApp before it,
// removeFromSuperview in completion) untouched.
// Every other transition goes to the original IMP.
enum LCSetGoNoCurl {
    private static var originalIMP: IMP?
    private static var installed = false
    private static var suppressed = 0

    static func install() {
        guard !installed else { return }
        let sel = Selector((
            "transitionWithView:duration:options:animations:completion:"))
        guard let method = class_getClassMethod(
            UIView.self, sel) else {
            lcSetGoLog("no-curl hook skipped: transitionWithView not found")
            return
        }
        originalIMP = method_getImplementation(method)
        typealias AnimBlock = @convention(block) () -> Void
        typealias CompBlock = @convention(block) (Bool) -> Void
        let block: @convention(block) (
            AnyObject, UIView, TimeInterval,
            UIView.AnimationOptions,
            AnimBlock?, CompBlock?) -> Void = {
            cls, view, duration, options,
            animations, completion in
            if options.contains(.transitionCurlUp)
                || options.contains(.transitionCurlDown) {
                LCSetGoNoCurl.suppressed += 1
                lcSetGoLog("no-curl suppressed #\(LCSetGoNoCurl.suppressed) hidden=\(view.isHidden) alpha=\(view.alpha)")
                view.layer.removeAllAnimations()
                animations?()
                completion?(true)
                return
            }
            guard let imp = LCSetGoNoCurl.originalIMP else {
                animations?()
                completion?(true)
                return
            }
            typealias Fn = @convention(c) (
                AnyObject, Selector, UIView, TimeInterval,
                UIView.AnimationOptions,
                AnimBlock?, CompBlock?) -> Void
            unsafeBitCast(imp, to: Fn.self)(
                cls, sel, view, duration, options,
                animations, completion)
        }
        method_setImplementation(
            method, imp_implementationWithBlock(block))
        installed = true
        lcSetGoLog("no-curl hook installed")
    }
}


// MARK: - 默认覆盖安装 (1.28.15, Jonny)
//
// LC upstream installIpaFile: same bundle id
// already installed -> UIAlertController
// (title lc.appList.installation, message
// lc.appList.installReplaceTip) with choices
// [安装为新App (.default)] + one .destructive
// action per existing copy (title = relative
// bundle path) + cancel 终止安装. Picking a
// destructive action replaces that bundle and
// LCAppModel.copy carries settings/data
// container over -- exactly the screenshot
// feature 默认覆盖安装 in newer builds.
// Set: panel switch, default ON. Hook
// presentViewController: when that exact
// alert is presented and the switch is on,
// present it invisible (alpha 0, no
// animation) and immediately fire the first
// destructive action's handler, so the host
// continuation resumes through its own
// dismiss path. No destructive action (orphan
// folder only) or switch off -> untouched.
enum LCSetGoDefaultOverwrite {
    static let defaultsKey = "LCSetGoDefaultOverwriteInstall"
    static var enabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: defaultsKey) == nil
            || defaults.bool(forKey: defaultsKey)
    }

    private static var originalIMP: IMP?
    private static var installed = false
    private static var ghostWindow: UIWindow?

    static func install() {
        guard !installed else { return }
        let sel = Selector((
            "presentViewController:animated:completion:"))
        guard let method = class_getInstanceMethod(
            UIViewController.self, sel) else {
            lcSetGoLog("default overwrite hook skipped: present not found")
            return
        }
        originalIMP = method_getImplementation(method)
        typealias CompBlock = @convention(block) () -> Void
        let block: @convention(block) (
            UIViewController, UIViewController,
            Bool, CompBlock?) -> Void = {
            presenter, presented, animated, completion in
            let callOriginal = {
                guard let imp = LCSetGoDefaultOverwrite.originalIMP else {
                    completion?()
                    return
                }
                typealias Fn = @convention(c) (
                    UIViewController, Selector,
                    UIViewController, Bool, CompBlock?) -> Void
                unsafeBitCast(imp, to: Fn.self)(
                    presenter, sel, presented,
                    animated, completion)
            }
            if let alert = presented as? UIAlertController,
               LCSetGoDownloadBar.shouldSuppressCancelError(alert) {
                lcSetGoLog("download cancel error alert suppressed")
                completion?()
                return
            }
            guard LCSetGoDefaultOverwrite.enabled,
                  let alert = presented as? UIAlertController,
                  alert.preferredStyle == .alert,
                  LCSetGoDefaultOverwrite.isReplaceAlert(alert),
                  let action = alert.actions.first(
                      where: { $0.style == .destructive }),
                  let handler = LCSetGoDefaultOverwrite
                      .handler(of: action)
            else {
                callOriginal()
                return
            }
            lcSetGoLog("default overwrite auto replace title=\(action.title ?? "?") actions=\(alert.actions.count)")
            // 1.29.1: alpha-0 alert still flashed
            // the system dimming backdrop for a
            // frame (Jonny video). Present in a
            // separate alpha-0 window instead:
            // alert + dimming render there,
            // main window untouched, host
            // choose() dismiss completion still
            // resumes its continuation.
            guard let imp = LCSetGoDefaultOverwrite.originalIMP,
                  let scene = presenter.viewIfLoaded?.window?.windowScene
                      ?? UIApplication.shared.connectedScenes
                          .compactMap({ $0 as? UIWindowScene }).first
            else {
                handler(action)
                completion?()
                return
            }
            let ghost = UIWindow(windowScene: scene)
            ghost.windowLevel = UIWindow.Level(rawValue: 2001)
            ghost.alpha = 0
            ghost.isUserInteractionEnabled = false
            let root = UIViewController()
            ghost.rootViewController = root
            ghost.isHidden = false
            LCSetGoDefaultOverwrite.ghostWindow = ghost
            typealias Fn = @convention(c) (
                UIViewController, Selector,
                UIViewController, Bool, CompBlock?) -> Void
            unsafeBitCast(imp, to: Fn.self)(
                root, sel, alert, false) {
                    completion?()
                    handler(action)
                    DispatchQueue.main.asyncAfter(
                        deadline: .now() + 1.0) {
                        ghost.isHidden = true
                        if LCSetGoDefaultOverwrite.ghostWindow === ghost {
                            LCSetGoDefaultOverwrite.ghostWindow = nil
                        }
                    }
                }
        }
        method_setImplementation(
            method, imp_implementationWithBlock(block))
        installed = true
        lcSetGoLog("default overwrite hook installed enabled=\(enabled)")
    }

    /// Exact upstream replace alert: message is
    /// lc.appList.installReplaceTip in some
    /// locale, or title 安装/Installation plus
    /// an 安装为新App choice. Fail closed:
    /// anything else presents normally.
    private static func isReplaceAlert(
        _ alert: UIAlertController) -> Bool {
        let messages = [
            "已有相同包名的App存在",
            "There is an existing application with the same bundle identifier",
            "有一個具有相同捆綁識別符號的現有應用程式",
        ]
        if let message = alert.message,
           messages.contains(where: { message.contains($0) }) {
            return true
        }
        let titles = ["安装", "Installation", "安裝"]
        let asNew = ["安装为新App", "Install as new", "安裝為新的App"]
        return titles.contains(alert.title ?? "")
            && alert.actions.contains {
                asNew.contains($0.title ?? "")
            }
    }

    /// UIAlertAction's handler block is private;
    /// KVC reaches it. Nil -> caller presents
    /// the alert normally (fail closed).
    private static func handler(
        of action: UIAlertAction
    ) -> ((UIAlertAction) -> Void)? {
        guard action.responds(to: Selector(("handler"))),
              let value = action.value(forKey: "handler")
        else { return nil }
        typealias HandlerBlock =
            @convention(block) (UIAlertAction) -> Void
        let block = unsafeBitCast(
            value as AnyObject, to: HandlerBlock.self)
        return { block($0) }
    }
}


// MARK: - 下载进度顶部胶囊 (1.29.1, Jonny)
//
// LC link install shows a centered SwiftUI
// DownloadAlert overlay (LCDownloadView:
// DownloadAlertModifier on LCTabView, driven
// by DownloadHelper.isDownloading). Jonny:
// no big box in front, move progress to the
// install progress bar area. Set hooks the
// upstream DownloadDelegate URLSession
// callbacks (NSObject, ObjC selectors),
// shows a top capsule with progress + % +
// cancel, and hides the overlay layers
// (dim + 300pt card subtree) while active,
// restoring opacity when done. Fail-closed:
// class/selector missing -> log, untouched.
enum LCSetGoDownloadBar {
    private static var installed = false
    private static var nativeBar: UIProgressView?
    private static var ownBar = false
    private static var task: URLSessionDownloadTask?
    private static var scanTimer: Timer?
    private static var scanLink: CADisplayLink?
    private static var hidden: [(CALayer, Float)] = []
    private static var active = false
    private static var inHide = false
    private static var suppressErrorUntil = Date.distantPast

    static func install() {
        guard !installed else { return }
        let names = ["LiveContainerSwiftUI.DownloadDelegate",
                     "DownloadDelegate"]
        guard let cls = names.compactMap({
            NSClassFromString($0) }).first else {
            lcSetGoLog("download bar hook skipped: delegate class not found")
            return
        }
        typealias WriteFn = @convention(c) (
            AnyObject, Selector, URLSession,
            URLSessionDownloadTask, Int64, Int64, Int64) -> Void
        let writeSel = Selector((
            "URLSession:downloadTask:didWriteData:totalBytesWritten:totalBytesExpectedToWrite:"))
        guard let m = class_getInstanceMethod(cls, writeSel) else {
            lcSetGoLog("download bar hook skipped: didWriteData not found")
            return
        }
        let origWrite = method_getImplementation(m)
        let writeBlock: @convention(block) (
            AnyObject, URLSession, URLSessionDownloadTask,
            Int64, Int64, Int64) -> Void = {
            obj, session, dlTask, written, totalWritten, expected in
            unsafeBitCast(origWrite, to: WriteFn.self)(
                obj, writeSel, session, dlTask,
                written, totalWritten, expected)
            LCSetGoDownloadBar.update(
                task: dlTask, done: totalWritten, total: expected)
        }
        method_setImplementation(
            m, imp_implementationWithBlock(writeBlock))

        typealias DoneFn = @convention(c) (
            AnyObject, Selector, URLSession,
            URLSessionTask, Error?) -> Void
        let doneSel = Selector((
            "URLSession:task:didCompleteWithError:"))
        if let dm = class_getInstanceMethod(cls, doneSel) {
            let origDone = method_getImplementation(dm)
            let doneBlock: @convention(block) (
                AnyObject, URLSession, URLSessionTask,
                Error?) -> Void = { obj, session, t, err in
                unsafeBitCast(origDone, to: DoneFn.self)(
                    obj, doneSel, session, t, err)
                LCSetGoDownloadBar.finish()
            }
            method_setImplementation(
                dm, imp_implementationWithBlock(doneBlock))
        }
        installPreArmHooks()
        installLayerHooks()
        installed = true
        lcSetGoLog("download bar hook installed")
    }


    /// 1.29.2: overlay renders when
    /// isDownloading flips, before first
    /// didWriteData (0KB frame, capsule late).
    /// DownloadHelper creates the session +
    /// DownloadDelegate synchronously right
    /// after flipping isDownloading, before
    /// SwiftUI presents the overlay. Hook
    /// session creation to pre-arm: capsule
    /// same turn, display-link scan hides
    /// overlay layers the frame they appear.
    private static func installPreArmHooks() {
        let sessionCls: AnyClass = URLSession.self
        typealias InitFn = @convention(c) (
            AnyObject, Selector, URLSessionConfiguration,
            URLSessionDelegate?, OperationQueue?) -> AnyObject
        let initSel = Selector((
            "initWithConfiguration:delegate:delegateQueue:"))
        if let m = class_getInstanceMethod(sessionCls, initSel) {
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, URLSessionConfiguration,
                URLSessionDelegate?, OperationQueue?
            ) -> AnyObject = { obj, config, delegate, queue in
                let session = unsafeBitCast(orig, to: InitFn.self)(
                    obj, initSel, config, delegate, queue)
                if let delegate,
                   String(describing: type(of: delegate))
                       .contains("DownloadDelegate") {
                    LCSetGoDownloadBar.begin()
                }
                return session
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        typealias TaskFn = @convention(c) (
            AnyObject, Selector, URL) -> URLSessionDownloadTask
        let taskSel = Selector(("downloadTaskWithURL:"))
        if let m = class_getInstanceMethod(sessionCls, taskSel) {
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, URL) -> URLSessionDownloadTask = {
                obj, url in
                let dlTask = unsafeBitCast(orig, to: TaskFn.self)(
                    obj, taskSel, url)
                if let session = obj as? URLSession,
                   let delegate = session.delegate,
                   String(describing: type(of: delegate))
                       .contains("DownloadDelegate") {
                    LCSetGoDownloadBar.begin(task: dlTask)
                }
                return dlTask
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
    }

    /// 1.29.5 (Jonny): dim still flashes one
    /// frame. Two leaks: (1) display-link tick
    /// can run before SwiftUI commits the
    /// overlay layers that frame, so they
    /// present once and hide next tick;
    /// (2) SwiftUI opacity transition leaves a
    /// CABasicAnimation driving presentation
    /// opacity after model opacity is set 0.
    /// Fix: hook layer mounting + opacity sets
    /// so hiding happens synchronously in the
    /// same call stack that adds/raises the
    /// overlay, before presentation; hideOverlay
    /// also kills the opacity animation.
    /// Hooks only act while a download is
    /// active; otherwise pass through.
    private static func installLayerHooks() {
        let cls: AnyClass = CALayer.self
        typealias AddFn = @convention(c) (
            AnyObject, Selector, CALayer) -> Void
        for name in ["addSublayer:"] {
            let sel = Selector((name))
            guard let m = class_getInstanceMethod(cls, sel)
            else { continue }
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, CALayer) -> Void = { obj, sub in
                unsafeBitCast(orig, to: AddFn.self)(obj, sel, sub)
                LCSetGoDownloadBar.layerMounted(sub)
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        typealias InsertIdxFn = @convention(c) (
            AnyObject, Selector, CALayer, UInt32) -> Void
        let idxSel = Selector(("insertSublayer:atIndex:"))
        if let m = class_getInstanceMethod(cls, idxSel) {
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, CALayer, UInt32) -> Void = {
                obj, sub, idx in
                unsafeBitCast(orig, to: InsertIdxFn.self)(
                    obj, idxSel, sub, idx)
                LCSetGoDownloadBar.layerMounted(sub)
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        typealias InsertRelFn = @convention(c) (
            AnyObject, Selector, CALayer, CALayer?) -> Void
        for name in ["insertSublayer:below:",
                     "insertSublayer:above:"] {
            let sel = Selector((name))
            guard let m = class_getInstanceMethod(cls, sel)
            else { continue }
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, CALayer, CALayer?) -> Void = {
                obj, sub, rel in
                unsafeBitCast(orig, to: InsertRelFn.self)(
                    obj, sel, sub, rel)
                LCSetGoDownloadBar.layerMounted(sub)
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        typealias ReplaceFn = @convention(c) (
            AnyObject, Selector, CALayer, CALayer) -> Void
        let repSel = Selector(("replaceSublayer:with:"))
        if let m = class_getInstanceMethod(cls, repSel) {
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, CALayer, CALayer) -> Void = {
                obj, old, new in
                unsafeBitCast(orig, to: ReplaceFn.self)(
                    obj, repSel, old, new)
                LCSetGoDownloadBar.layerMounted(new)
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        typealias OpacityFn = @convention(c) (
            AnyObject, Selector, Float) -> Void
        let opSel = Selector(("setOpacity:"))
        if let m = class_getInstanceMethod(cls, opSel) {
            let orig = method_getImplementation(m)
            let block: @convention(block) (
                AnyObject, Float) -> Void = { obj, value in
                unsafeBitCast(orig, to: OpacityFn.self)(
                    obj, opSel, value)
                if value > 0, let layer = obj as? CALayer {
                    LCSetGoDownloadBar.layerMounted(layer)
                }
            }
            method_setImplementation(
                m, imp_implementationWithBlock(block))
        }
        lcSetGoLog("download layer hooks installed")
    }

    /// Synchronous same-stack hide when a layer
    /// mounts or raises opacity during an active
    /// download. Cheap gates first: only layers
    /// already in a window, plausibly fullscreen
    /// dim or the 300pt card, trigger a scan.
    fileprivate static func layerMounted(_ layer: CALayer) {
        guard active, !inHide, Thread.isMainThread else { return }
        guard layer.opacity > 0 else { return }
        var node: CALayer? = layer
        var inWindow = false
        while let current = node {
            if current.delegate is UIWindow {
                inWindow = true; break
            }
            node = current.superlayer
        }
        guard inWindow, let window = keyWindow() else { return }
        let win = window.bounds
        let frame = layer.convert(layer.bounds, to: window.layer)
        let dimLike = frame.width >= win.width * 0.9
            && frame.height >= win.height * 0.85
        let cardLike = abs(frame.width - 300) < 40
            && frame.height > 80 && frame.height < 320
            && abs(frame.midX - win.midX) < 60
        // A fresh container may mount before its
        // children get final frames; a fullscreen
        // container counts too (scan decides).
        guard dimLike || cardLike else { return }
        hideOverlay()
    }

    private static func begin(
        task dlTask: URLSessionDownloadTask? = nil) {
        let work = {
            if let dlTask { task = dlTask }
            guard !active else { return }
            active = true
            lcSetGoLog("download bar pre-arm")
            showProgress(done: 0, total: 0)
            hideOverlay()
            startScan()
        }
        if Thread.isMainThread { work() }
        else { DispatchQueue.main.async(execute: work) }
    }

    private static func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
            ?? UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }.first
    }

    private static func update(
        task dlTask: URLSessionDownloadTask,
        done: Int64, total: Int64) {
        DispatchQueue.main.async {
            task = dlTask
            if !active { begin(task: dlTask) }
            showProgress(done: done, total: total)
            hideOverlay()
        }
    }

    private static func finish() {
        DispatchQueue.main.async {
            guard active else { return }
            active = false
            scanTimer?.invalidate(); scanTimer = nil
            scanLink?.invalidate(); scanLink = nil
            for (layer, opacity) in hidden {
                layer.opacity = opacity
            }
            hidden.removeAll()
            if ownBar { nativeBar?.removeFromSuperview() }
            else { nativeBar?.isHidden = true }
            nativeBar = nil; ownBar = false; task = nil
            lcSetGoLog("download bar hide, overlay restored")
        }
    }

    private static func startScan() {
        scanTimer?.invalidate()
        scanTimer = Timer.scheduledTimer(
            withTimeInterval: 0.15, repeats: true) { _ in
            if active { hideOverlay() }
        }
        // Per-frame scan: hide overlay layers
        // in the same frame SwiftUI adds them,
        // before presentation.
        scanLink?.invalidate()
        let link = CADisplayLink(
            target: LCSetGoDownloadBarTarget.shared,
            selector: #selector(
                LCSetGoDownloadBarTarget.scanTick))
        link.preferredFrameRateRange =
            CAFrameRateRange(minimum: 60, maximum: 120,
                             preferred: 120)
        link.add(to: .main, forMode: .common)
        scanLink = link
    }

    fileprivate static func scanTick() {
        if active { hideOverlay() }
    }

    /// 1.29.3 (Jonny): all downloads (overwrite
    /// and new install) drive LC native install
    /// progress bar; no icon ring, no capsule.
    private static func showProgress(done: Int64, total: Int64) {
        showNativeBar(done: done, total: total)
    }

    private static func showNativeBar(done: Int64, total: Int64) {
        guard let window = keyWindow() else { return }
        if nativeBar == nil || nativeBar?.window == nil {
            nativeBar = findNativeBar(in: window)
            ownBar = false
            if nativeBar == nil, let navBar = findNavBar(in: window) {
                let bar = UIProgressView(progressViewStyle: .bar)
                attach(bar, to: navBar)
                nativeBar = bar; ownBar = true
            }
            if nativeBar != nil {
                lcSetGoLog("download native bar own=\(ownBar)")
            }
        }
        guard let bar = nativeBar else { return }
        bar.isHidden = false
        if total > 0 {
            bar.setProgress(
                min(1, max(0, Float(done) / Float(total))),
                animated: false)
        } else if bar.progress == 0 {
            bar.setProgress(0.02, animated: false)
        }
    }

    private static func findNativeBar(
        in window: UIWindow) -> UIProgressView? {
        var found: UIProgressView?
        func walk(_ view: UIView) {
            if found != nil { return }
            if let bar = view as? UIProgressView,
               view.superview is UINavigationBar
                || String(describing: type(of: view.superview ?? view))
                    .contains("NavigationBar") {
                found = bar; return
            }
            for sub in view.subviews { walk(sub) }
        }
        walk(window)
        return found
    }

    private static func findNavBar(
        in window: UIWindow) -> UINavigationBar? {
        var found: UINavigationBar?
        func walk(_ view: UIView) {
            if found != nil { return }
            if let bar = view as? UINavigationBar,
               !bar.isHidden, bar.bounds.width > 100 {
                found = bar; return
            }
            for sub in view.subviews { walk(sub) }
        }
        walk(window)
        return found
    }

    private static func attach(
        _ bar: UIProgressView, to navBar: UINavigationBar) {
        let row = navBar.subviews.first {
            let name = NSStringFromClass($0.classForCoder)
            return name == "_UINavigationBarContentView"
                || name == "UIKit.NavigationBarContentView"
        } ?? navBar
        bar.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(
                equalTo: row.leadingAnchor),
            bar.trailingAnchor.constraint(
                equalTo: row.trailingAnchor),
            bar.bottomAnchor.constraint(
                equalTo: row.bottomAnchor),
        ])
    }

    fileprivate static func cancelTapped() {
        lcSetGoLog("download bar cancel tapped")
        // task.cancel alone surfaces NSURLErrorCancelled
        // as an error alert (helper.cancel sets the
        // cancelled flag first; we cannot reach it).
        // Suppress that one alert for 5s.
        suppressErrorUntil = Date().addingTimeInterval(5)
        task?.cancel()
    }

    static func shouldSuppressCancelError(
        _ alert: UIAlertController) -> Bool {
        guard Date() < suppressErrorUntil else { return false }
        let text = ((alert.title ?? "") + " "
            + (alert.message ?? "")).lowercased()
        return text.contains("cancel")
            || text.contains("取消") || text.contains("error")
            || text.contains("错误") || text.contains("錯誤")
    }

    /// Hide SwiftUI DownloadAlert overlay:
    /// fullscreen dim (Color.black.opacity(0.2),
    /// sibling of the 300pt card in upstream
    /// LCDownloadView) and every topmost layer
    /// inside the card rect. Restored on finish.
    /// 1.29.4 (Jonny): screen still dimmed --
    /// card hid but dim stayed. SwiftUI Color
    /// does not reliably land as a layer with
    /// backgroundColor alpha 0.1-0.35 (it can be
    /// layer opacity, or drawn contents), so the
    /// old isDim test missed it. Now: dim scan
    /// runs even without the card, effective
    /// alpha = bg alpha x layer opacity, drawn
    /// leaf layers count, and fullscreen small
    /// sibling subtrees along the card ancestor
    /// chain (dim is the card's sibling) hide too.
    private static func hideOverlay() {
        guard !inHide, let window = keyWindow() else { return }
        inHide = true
        defer { inHide = false }
        let win = window.bounds
        var cardLayer: CALayer?
        var cardRect: CGRect?
        var layers: [CALayer] = []
        func walk(_ layer: CALayer) {
            layers.append(layer)
            for sub in layer.sublayers ?? [] { walk(sub) }
        }
        walk(window.layer)
        for layer in layers {
            let frame = layer.convert(layer.bounds, to: window.layer)
            if abs(frame.width - 300) < 6,
               frame.height > 100, frame.height < 260,
               abs(frame.midX - win.midX) < 8,
               abs(frame.midY - win.midY) < 120,
               layer.cornerRadius > 8 {
                cardLayer = layer
                cardRect = frame
                break
            }
        }
        func fullscreenish(_ frame: CGRect) -> Bool {
            frame.width >= win.width * 0.9
                && frame.height >= win.height * 0.85
                && abs(frame.midX - win.midX) < 60
                && abs(frame.midY - win.midY) < 80
        }
        func descendantCount(_ layer: CALayer, cap: Int) -> Int {
            var count = 0
            for sub in layer.sublayers ?? [] {
                count += 1 + descendantCount(sub, cap: cap)
                if count > cap { return count }
            }
            return count
        }
        var toHide: [CALayer] = []
        var dimCount = 0
        // Dim candidates anywhere: fullscreen,
        // translucent dark fill however SwiftUI
        // landed it, small subtree (not desktop).
        for layer in layers where layer !== window.layer {
            if hidden.contains(where: { $0.0 === layer }) { continue }
            if let cardLayer, layer === cardLayer
                || isDescendant(cardLayer, of: layer) { continue }
            let frame = layer.convert(layer.bounds, to: window.layer)
            guard fullscreenish(frame) else { continue }
            guard descendantCount(layer, cap: 4) <= 4 else { continue }
            let bgAlpha = layer.backgroundColor?.alpha ?? 0
            let effective = bgAlpha * CGFloat(layer.opacity)
            let translucentFill = layer.backgroundColor != nil
                && effective > 0.04 && effective < 0.55
            let translucentDrawn = layer.contents != nil
                && layer.opacity > 0.04 && layer.opacity < 0.55
            if translucentFill || translucentDrawn {
                toHide.append(layer)
                dimCount += 1
            }
        }
        // Dim as card sibling: walk up from the
        // card, hide fullscreen small sibling
        // subtrees (desktop content sibling has
        // many descendants and is excluded).
        if let cardLayer {
            var node: CALayer? = cardLayer
            var depth = 0
            while let current = node, depth < 6 {
                if let parent = current.superlayer {
                    for sibling in parent.sublayers ?? []
                    where sibling !== current {
                        if hidden.contains(where: {
                            $0.0 === sibling }) { continue }
                        if toHide.contains(where: {
                            $0 === sibling }) { continue }
                        let frame = sibling.convert(
                            sibling.bounds, to: window.layer)
                        if fullscreenish(frame),
                           descendantCount(sibling, cap: 4) <= 4 {
                            toHide.append(sibling)
                            dimCount += 1
                        }
                    }
                }
                node = current.superlayer
                depth += 1
            }
        }
        // Card subtree layers.
        if let card = cardRect {
            let expanded = card.insetBy(dx: -4, dy: -4)
            for layer in layers where layer !== window.layer {
                if hidden.contains(where: { $0.0 === layer }) { continue }
                if toHide.contains(where: { $0 === layer }) { continue }
                let frame = layer.convert(layer.bounds, to: window.layer)
                if expanded.contains(frame),
                   frame.width > 4, frame.height > 4 {
                    toHide.append(layer)
                }
            }
        }
        // Only topmost: skip descendants of a
        // layer already being hidden, and never
        // hide our own native bar subtree.
        let barLayer = nativeBar?.layer
        var added = 0
        for layer in toHide {
            var node: CALayer? = layer
            var skip = false
            while let current = node {
                if current === barLayer { skip = true; break }
                node = current.superlayer
            }
            if skip { continue }
            if toHide.contains(where: {
                $0 !== layer && isDescendant(layer, of: $0)
            }) { continue }
            hidden.append((layer, layer.opacity))
            // 1.29.5: kill SwiftUI opacity
            // transition animation, else
            // presentation opacity keeps
            // fading in over model 0 = flash.
            layer.removeAnimation(forKey: "opacity")
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.opacity = 0
            CATransaction.commit()
            added += 1
        }
        if added > 0 {
            lcSetGoLog("download overlay hidden layers=\(hidden.count) dim=\(dimCount)")
        }
    }

    private static func isDescendant(
        _ layer: CALayer, of ancestor: CALayer) -> Bool {
        var node = layer.superlayer
        while let current = node {
            if current === ancestor { return true }
            node = current.superlayer
        }
        return false
    }
}

final class LCSetGoDownloadBarTarget: NSObject {
    static let shared = LCSetGoDownloadBarTarget()
    @objc func cancel() { LCSetGoDownloadBar.cancelTapped() }
    @objc func scanTick() { LCSetGoDownloadBar.scanTick() }
}


// MARK: - 应用保活 (1.28.17, Jonny)
//
// CZFKeepAlive route, inspected from the dylib
// Jonny supplied: AVAudioSession playback +
// mixWithOthers, a generated silent WAV looped
// at volume 0 in an AVAudioPlayer, a watchdog
// timer that restarts playback if it stops,
// background/foreground + interruption +
// media-services observers, and a continuous-
// background limit after which it stops (battery
// guard; foreground resets the clock).
//
// Set shape: panel switch 应用保活, default OFF,
// mirrored to the app-group suite; the guest
// process (multitask LiveProcess or classic,
// global copy) reads it and runs the loop.
// A Darwin notify carries panel flips to
// running guests. AVFoundation is reached by
// runtime class/selector lookup only, so the
// dependency set is unchanged; any lookup
// failure is fail-closed (no keepalive, guest
// untouched). Note: this keeps the guest
// process resident; it cannot stop iOS from
// killing it under memory pressure, and it
// costs some battery while backgrounded.
enum LCSetGoKeepAlive {
    static let defaultsKey = "LCSetGoAppKeepAlive"
    /// Continuous background cap, seconds.
    private static let limitSeconds: TimeInterval = 4 * 3600
    private static let watchdogInterval: TimeInterval = 15
    private static let changedName = CFNotificationName(
        "com.jonny.lcsetgo.keepAliveChanged" as CFString)

    static var enabled: Bool {
        if let shared = LCSetGoTrafficLights.sharedDefaults(),
           shared.object(forKey: defaultsKey) != nil {
            return shared.bool(forKey: defaultsKey)
        }
        return UserDefaults.standard.bool(forKey: defaultsKey)
    }

    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        LCSetGoTrafficLights.sharedDefaults()?.set(
            on, forKey: defaultsKey)
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            changedName, nil, nil, true)
        lcSetGoLog("keepalive switch=\(on)")
    }

    private static var player: NSObject?
    private static var watchdog: Timer?
    private static var observersInstalled = false
    private static var inBackground = false
    private static var backgroundSince: Date?
    private static var limitHit = false
    private static let token = NSObject()

    /// Guest entry. Always installs the toggle
    /// observer; playback only when enabled.
    static func startGuest() {
        installObservers()
        guard enabled else {
            lcSetGoGuestLog("keepalive off, not started")
            return
        }
        startPlayback(reason: "launch")
    }

    private static func installObservers() {
        guard !observersInstalled else { return }
        observersInstalled = true
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(token).toOpaque(),
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    LCSetGoKeepAlive.toggleChanged()
                }
            },
            changedName.rawValue, nil, .deliverImmediately)
        let center = NotificationCenter.default
        center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil, queue: .main) { _ in
            inBackground = true
            if backgroundSince == nil {
                backgroundSince = Date()
            }
            if enabled && !limitHit {
                startPlayback(reason: "background")
            }
            lcSetGoGuestLog(
                "keepalive didEnterBackground playing=\(isPlaying)")
        }
        center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil, queue: .main) { _ in
            inBackground = false
            backgroundSince = nil
            limitHit = false
            if enabled {
                startPlayback(reason: "foreground")
            }
        }
        // AVAudioSession notifications by name, no
        // AVFoundation import needed.
        center.addObserver(
            forName: Notification.Name(
                "AVAudioSessionInterruptionNotification"),
            object: nil, queue: .main) { note in
            // type 1 = ended; restart if we should
            // be playing.
            let type = (note.userInfo?[
                "AVAudioSessionInterruptionTypeKey"]
                as? NSNumber)?.intValue ?? -1
            lcSetGoGuestLog(
                "keepalive interruption type=\(type) bg=\(inBackground)")
            if type == 1 && enabled && !limitHit {
                startPlayback(reason: "interruptionEnded")
            }
        }
        for name in [
            "AVAudioSessionMediaServicesWereLostNotification",
            "AVAudioSessionMediaServicesWereResetNotification",
        ] {
            center.addObserver(
                forName: Notification.Name(name),
                object: nil, queue: .main) { _ in
                lcSetGoGuestLog(
                    "keepalive mediaServices \(name) bg=\(inBackground) playing=\(isPlaying)")
                player = nil
                if enabled && !limitHit {
                    startPlayback(reason: "mediaServicesReset")
                }
            }
        }
    }

    private static func toggleChanged() {
        if enabled {
            limitHit = false
            startPlayback(reason: "switchOn")
        } else {
            stopPlayback(reason: "switchOff")
        }
    }

    private static var isPlaying: Bool {
        guard let player,
              player.responds(to: Selector(("isPlaying")))
        else { return false }
        return (player.value(forKey: "isPlaying")
            as? NSNumber)?.boolValue ?? false
    }

    private static func startPlayback(reason: String) {
        guard enabled, !limitHit else { return }
        if isPlaying {
            armWatchdog()
            return
        }
        guard configureSession(), let newPlayer = makePlayer()
        else {
            lcSetGoGuestLog(
                "keepalive start failed reason=\(reason)")
            armWatchdog()
            return
        }
        player = newPlayer
        _ = callBool(newPlayer, "prepareToPlay")
        let played = callBool(newPlayer, "play")
        lcSetGoGuestLog(
            "keepalive start reason=\(reason) playing=\(isPlaying) play=\(played) pid=\(ProcessInfo.processInfo.processIdentifier)")
        armWatchdog()
    }

    private static func stopPlayback(reason: String) {
        watchdog?.invalidate()
        watchdog = nil
        if let player { _ = callBool(player, "pause") }
        player = nil
        lcSetGoGuestLog("keepalive stop reason=\(reason)")
    }

    private static func armWatchdog() {
        guard watchdog == nil else { return }
        let timer = Timer.scheduledTimer(
            withTimeInterval: watchdogInterval,
            repeats: true) { _ in
            watchdogTick()
        }
        timer.tolerance = 5
        watchdog = timer
    }

    private static func watchdogTick() {
        guard enabled else {
            stopPlayback(reason: "switchOff")
            return
        }
        if inBackground, let since = backgroundSince,
           Date().timeIntervalSince(since) > limitSeconds {
            limitHit = true
            stopPlayback(reason: "limit")
            return
        }
        if !isPlaying && !limitHit {
            lcSetGoGuestLog(
                "keepalive watchdog restart bg=\(inBackground)")
            player = nil
            startPlayback(reason: "watchdog")
        }
    }

    /// BOOL-returning no-arg selector via IMP
    /// (perform would misread the return value).
    private static func callBool(
        _ object: NSObject, _ name: String) -> Bool {
        let sel = Selector((name))
        guard object.responds(to: sel),
              let method = class_getInstanceMethod(
                  type(of: object), sel)
        else { return false }
        typealias Fn = @convention(c) (
            NSObject, Selector) -> Bool
        return unsafeBitCast(
            method_getImplementation(method),
            to: Fn.self)(object, sel)
    }

    /// AVAudioSession.sharedInstance()
    /// setCategory(.playback, options:
    /// .mixWithOthers) + setActive(true), all by
    /// runtime lookup. Category raw value is the
    /// AVAudioSessionCategoryPlayback string;
    /// mixWithOthers = 1 << 0.
    private static func configureSession() -> Bool {
        guard let cls = NSClassFromString("AVAudioSession")
                as? NSObject.Type,
              cls.responds(to: Selector(("sharedInstance"))),
              let session = cls.perform(
                Selector(("sharedInstance")))?
                .takeUnretainedValue() as? NSObject
        else { return false }
        let setCategory = Selector(
            ("setCategory:withOptions:error:"))
        guard session.responds(to: setCategory),
              let method = class_getInstanceMethod(
                  type(of: session), setCategory)
        else { return false }
        typealias CatFn = @convention(c) (
            NSObject, Selector, NSString, UInt,
            AutoreleasingUnsafeMutablePointer<NSError?>?)
            -> Bool
        var error: NSError?
        let ok = unsafeBitCast(
            method_getImplementation(method),
            to: CatFn.self)(
                session, setCategory,
                "AVAudioSessionCategoryPlayback" as NSString,
                1, &error)
        if !ok {
            lcSetGoGuestLog(
                "keepalive session category error=\(error?.localizedDescription ?? "?")")
            return false
        }
        let setActive = Selector(("setActive:error:"))
        guard session.responds(to: setActive),
              let activeMethod = class_getInstanceMethod(
                  type(of: session), setActive)
        else { return false }
        typealias ActiveFn = @convention(c) (
            NSObject, Selector, Bool,
            AutoreleasingUnsafeMutablePointer<NSError?>?)
            -> Bool
        error = nil
        let active = unsafeBitCast(
            method_getImplementation(activeMethod),
            to: ActiveFn.self)(
                session, setActive, true, &error)
        if !active {
            lcSetGoGuestLog(
                "keepalive session active error=\(error?.localizedDescription ?? "?")")
        }
        return active
    }

    /// AVAudioPlayer(data: silentWAV), loops
    /// forever, volume 0.
    private static func makePlayer() -> NSObject? {
        guard let cls = NSClassFromString("AVAudioPlayer")
                as? NSObject.Type
        else { return nil }
        let allocSel = Selector(("alloc"))
        guard cls.responds(to: allocSel),
              let allocated = cls.perform(allocSel)?
                .takeUnretainedValue() as? NSObject
        else { return nil }
        let initSel = Selector(("initWithData:error:"))
        guard allocated.responds(to: initSel),
              let method = class_getInstanceMethod(
                  type(of: allocated), initSel)
        else { return nil }
        typealias InitFn = @convention(c) (
            NSObject, Selector, NSData,
            AutoreleasingUnsafeMutablePointer<NSError?>?)
            -> NSObject?
        var error: NSError?
        guard let player = unsafeBitCast(
            method_getImplementation(method),
            to: InitFn.self)(
                allocated, initSel,
                silentWAVData() as NSData, &error)
        else {
            lcSetGoGuestLog(
                "keepalive player init error=\(error?.localizedDescription ?? "?")")
            return nil
        }
        player.setValue(-1, forKey: "numberOfLoops")
        player.setValue(Float(0), forKey: "volume")
        return player
    }

    /// 1s of 8kHz 16-bit mono silence, WAV.
    private static func silentWAVData() -> Data {
        let sampleRate: UInt32 = 8000
        let dataBytes: UInt32 = sampleRate * 2
        var data = Data()
        func append32(_ value: UInt32) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 4))
        }
        func append16(_ value: UInt16) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 2))
        }
        data.append(Data("RIFF".utf8))
        append32(36 + dataBytes)
        data.append(Data("WAVE".utf8))
        data.append(Data("fmt ".utf8))
        append32(16)
        append16(1)              // PCM
        append16(1)              // mono
        append32(sampleRate)
        append32(sampleRate * 2) // byte rate
        append16(2)              // block align
        append16(16)             // bits
        data.append(Data("data".utf8))
        append32(dataBytes)
        data.append(Data(count: Int(dataBytes)))
        return data
    }
}

// MARK: - 隐藏窗口栏 (1.1.0)
//
// The multitask window bar is DecoratedAppSceneViewController's
// UINavigationBar. Upstream updateVerticalConstraints already
// contains the whole hide path (bar height 0, guest constraints
// to the view edge, maximized safe area keyed off
// navigationBar.hidden) — it just only triggers when the Dock
// is collapsed AND the window is maximized. vaeann's fork
// replaced that condition with the LCHideWindowBar defaults
// key so every window hides the bar.
//
// Set does the same from a plugin: replace the one method,
// copy upstream's body verbatim, change only the condition.
// Switch off -> call the original implementation untouched
// (upstream condition). Switch on -> copied body with
// hideWindowBar = true for every multitask window. Any host
// lookup failure falls back to the original implementation;
// if the class or method is gone entirely, no hook is
// installed and LC runs as stock (fail closed).
enum LCSetGoWindowBar {
    /// Same key vaeann uses, standard defaults. Default off:
    /// only an explicit on hides the bar (vaeann defaults on).
    static let defaultsKey = "LCHideWindowBar"

    static var hideEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var originalIMP: IMP?
    private static var installed = false

    static func install() {
        guard !installed else { return }
        let sel = Selector(("updateVerticalConstraints"))
        guard let cls = NSClassFromString("DecoratedAppSceneViewController"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("window bar hook skipped: host class/method not found")
            return
        }
        originalIMP = method_getImplementation(method)
        let block: @convention(block) (NSObject) -> Void = { vc in
            LCSetGoWindowBar.update(vc)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        installed = true
        lcSetGoLog("window bar hook installed hide=\(hideEnabled)")
    }

    private static func callOriginal(_ vc: NSObject) {
        guard let originalIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector) -> Void
        unsafeBitCast(originalIMP, to: Fn.self)(
            vc, Selector(("updateVerticalConstraints")))
    }

    /// Host App Group defaults (LCMultitaskBottomWindowBar
    /// lives there), nil if the category is gone.
    private static func sharedDefaults() -> UserDefaults? {
        let sel = Selector(("lcSharedDefaults"))
        guard UserDefaults.responds(to: sel) else { return nil }
        return UserDefaults.perform(sel)?.takeUnretainedValue() as? UserDefaults
    }

    private static func update(_ vc: NSObject) {
        guard hideEnabled else {
            // Switch off: upstream condition, original code.
            callOriginal(vc)
            return
        }
        // Switch on: upstream body verbatim, hideWindowBar
        // forced true. Every host member is looked up at
        // runtime; anything missing -> original code.
        guard let host = vc as? UIViewController,
              let view = host.viewIfLoaded,
              let navigationBar = vc.value(forKey: "navigationBar") as? UIView,
              let appSceneVC = vc.value(forKey: "appSceneVC") as? UIViewController,
              let guestView = appSceneVC.viewIfLoaded else {
            lcSetGoLog("window bar hide fallback: host members missing")
            callOriginal(vc)
            return
        }
        view.layoutIfNeeded()
        UIView.animate(withDuration: 0.3) {
            let bottomWindowBar = sharedDefaults()?
                .bool(forKey: "LCMultitaskBottomWindowBar") ?? false
            let navBarHeight: CGFloat = 0
            navigationBar.alpha = 0
            navigationBar.isHidden = true

            // Update safe area insets (upstream, maximized only)
            let isMaximized = (vc.value(forKey: "isMaximized") as? NSNumber)?.boolValue ?? false
            if isMaximized {
                appSceneVC.setValue(true, forKey: "shouldSkipDebounceOnce")
                let updateSel = Selector(("updateSettingsWithBlock:"))
                if appSceneVC.responds(to: updateSel) {
                    let block: @convention(block) (NSObject) -> Void = { settings in
                        let frameSel = Selector(("updateMaximizedFrameWithSettings:"))
                        if vc.responds(to: frameSel) {
                            _ = vc.perform(frameSel, with: settings)
                        }
                    }
                    _ = appSceneVC.perform(updateSel, with: block)
                }
            }

            if let old = vc.value(forKey: "activatedVerticalConstraints")
                as? [NSLayoutConstraint] {
                NSLayoutConstraint.deactivate(old)
            }
            let constraints: [NSLayoutConstraint]
            if bottomWindowBar {
                constraints = [
                    guestView.topAnchor.constraint(equalTo: view.topAnchor),
                    guestView.bottomAnchor.constraint(
                        equalTo: view.bottomAnchor, constant: -navBarHeight),
                    navigationBar.heightAnchor.constraint(
                        equalToConstant: navBarHeight),
                ]
            } else {
                constraints = [
                    guestView.topAnchor.constraint(
                        equalTo: view.topAnchor, constant: navBarHeight),
                    guestView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                    navigationBar.heightAnchor.constraint(
                        equalToConstant: navBarHeight),
                ]
            }
            vc.setValue(constraints, forKey: "activatedVerticalConstraints")
            NSLayoutConstraint.activate(constraints)
            view.layoutIfNeeded()
        }
    }

    /// Switch flipped in the panel: re-run the (hooked) method
    /// on every open guest window so it applies immediately.
    /// New windows call it from setupDecoratedView themselves.
    static func refreshOpenWindows() {
        var found: [UIViewController] = []
        var seen = Set<ObjectIdentifier>()
        func collect(_ vc: UIViewController) {
            guard seen.insert(ObjectIdentifier(vc)).inserted else { return }
            if NSStringFromClass(type(of: vc)) == "DecoratedAppSceneViewController" {
                found.append(vc)
            }
            vc.children.forEach(collect)
            if let presented = vc.presentedViewController {
                collect(presented)
            }
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if let root = window.rootViewController { collect(root) }
            }
        }
        // Guest windows also live under the Dock manager's
        // hosting view; sweep it via _viewDelegate in case a
        // window VC is not reachable from the root hierarchy.
        // Captured manager only (1.10.1): the bare-name
        // lookup never resolved, and performing `shared`
        // would create it early (init force-unwraps the
        // key window).
        if let manager = LCSetGoQuickDock.capturedManager,
           let hosting = manager.value(forKey: "windowHostingView") as? UIView {
            for sub in hosting.subviews {
                if let vc = sub.perform(Selector(("_viewDelegate")))?
                    .takeUnretainedValue() as? UIViewController {
                    collect(vc)
                }
            }
        }
        let sel = Selector(("updateVerticalConstraints"))
        for vc in found where vc.responds(to: sel) {
            _ = vc.perform(sel)
        }
        lcSetGoLog("window bar refresh hide=\(hideEnabled) windows=\(found.count)")
    }
}


// MARK: - Dock 功能清理 (1.6.1)
//
// Jonny cut both Dock features (隐藏快捷栏 Dock +
// 折叠底部 Dock) in 1.6.1. All switch/gesture/locate
// code is deleted; the shortcut bar and bottom bar are
// left exactly as the host draws them. One cleanup
// remains: 1.5.0/1.6.0 forced the host
// LCHideCollapsedDock key on and saved its original
// value — restore it once, then drop our keys.
enum LCSetGoDockCleanup {
    static func runOnce() {
        let standard = UserDefaults.standard
        let savedKey = "LCSetGoSavedLCHideCollapsedDock"
        let hasSavedKey = "LCSetGoHasSavedLCHideCollapsedDock"
        guard standard.bool(forKey: hasSavedKey) else { return }
        let sel = Selector(("lcSharedDefaults"))
        if UserDefaults.responds(to: sel),
           let shared = UserDefaults.perform(sel)?
               .takeUnretainedValue() as? UserDefaults {
            let original = standard.bool(forKey: savedKey)
            shared.set(original, forKey: "LCHideCollapsedDock")
            lcSetGoLog("dock cleanup host LCHideCollapsedDock restored=\(original)")
        }
        standard.removeObject(forKey: savedKey)
        standard.removeObject(forKey: hasSavedKey)
        standard.removeObject(forKey: "LCSetGoHideDock")
        standard.removeObject(forKey: "lcTabBarMinimizeOnScroll")
    }
}

// MARK: - 隐藏快捷栏 (1.10.0)
//
// Reopened by Jonny after the 1.6.0 crash, on a
// different route. Upstream facts (MultitaskDock-
// View.swift, verified against source):
//   - MultitaskDockManager is an @objc class;
//     showDock / hideDock / showDockFromHidden /
//     toggleDockVisibility / addRunningApp:appUUID:
//     view: / removeRunningApp: are @objc methods.
//   - The host calls addRunningApp / removeRunning-
//     App from ObjC (DecoratedAppSceneViewController
//     init / app exit, LCUtils native-window open),
//     so those two hooks really fire.
//   - showDock is called from Swift inside the
//     manager (addRunningAppWithInfo); Swift-internal
//     calls go to the Swift entry point and bypass
//     the ObjC IMP, so hooking showDock alone would
//     NOT stop the dock appearing. The show hooks
//     below only catch ObjC-dispatch callers.
//   - hideDock guards isVisible, then animates the
//     hosting view to alpha 0 and clears isVisible;
//     showDock guards !isVisible and animates back.
//     Both are the host's own show/hide, reused
//     verbatim via their original IMPs.
//
// So: capture the manager instance from the add/
// remove hooks (never touch `shared` ourselves —
// its init force-unwraps the key window), mirror
// the running-app UUID set from the same hooks
// (host dedups adds and removeAlls removes, the
// set mirrors that). 1.10.2 suppressed the add
// itself to kill the show flash; 1.15.0 undoes
// that — restore looks windows up in the host
// apps list, so the add must land — and instead
// suppresses only the dock hosting view, instantly
// after the host's async show, no fade.
//
// Fail closed: class or any method missing -> no
// hook at all, LC runs as stock. Switch off ->
// every hook is a pure pass-through. LC's native
// LCHideCollapsedDock is never read or written.
enum LCSetGoQuickDock {
    /// Own switch, standard defaults. Default off.
    static let defaultsKey = "LCSetGoHideQuickDock"

    static var hideEnabled: Bool {
        // new快捷栏开 = 自动压原生栏 (1.28.4)
        UserDefaults.standard.bool(forKey: defaultsKey)
            || LCSetGoNewUI.quickBarEnabled
    }
    final class Entry {
        let uuid: String
        var name: String
        weak var view: UIView?
        var lastUsed = Date()
        var snapshot: UIImage?
        private var lastSnapshotAt = Date.distantPast
        init(uuid: String, name: String, view: UIView?) {
            self.uuid = uuid; self.name = name; self.view = view
        }
        /// 1.28.26: disabled. Capturing remote
        /// CALayerHost content is unsafe in LC
        /// host and snapshot was never read.
        func captureSnapshotIfVisible() {}
    }
    static var entries: [Entry] = []
    private static var iconCache: [String: UIImage] = [:]

    static func hostingView() -> UIView? {
        guard let manager,
              manager.responds(to: Selector(("windowHostingView")))
        else { return nil }
        return manager.value(forKey: "windowHostingView") as? UIView
    }

    /// 已在运行但 hook 没捕获的窗口 (开关后开/重启后),
    /// 从 hosting 子视图发现补齐条目。
    static func discoverExisting() {
        guard let hosting = hostingView() else { return }
        for sub in hosting.subviews {
            guard let vc = sub.perform(Selector(("_viewDelegate")))?
                    .takeUnretainedValue() as? UIViewController,
                  NSStringFromClass(type(of: vc))
                    .hasSuffix("DecoratedAppSceneViewController")
            else { continue }
            if entries.contains(where: { $0.view === sub }) { continue }
            let name = vc.title ?? "App"
            let uuid = "discovered-\(name)-\(ObjectIdentifier(sub).hashValue)"
            entries.append(Entry(uuid: uuid, name: name, view: sub))
            runningNamesByUUID[uuid] = name
            runningUUIDs.insert(uuid)
            lcSetGoLog("quick dock discovered existing name=\(name)")
        }
    }

    static func pruneEntries() {
        let before = entries.count
        let gone = entries.filter {
            $0.view == nil || $0.view?.superview == nil
        }
        entries.removeAll { $0.view == nil || $0.view?.superview == nil }
        for entry in gone
        where !entries.contains(where: { $0.name == entry.name }) {
            runningNamesByUUID = runningNamesByUUID.filter {
                $0.value != entry.name
            }
            runningUUIDs.remove(entry.uuid)
        }
        if entries.count != before {
            lcSetGoLog("quick dock pruned entries \(before)->\(entries.count)")
        }
    }

    static func bringToFront(uuid: String) {
        guard let entry = entries.first(where: { $0.uuid == uuid }),
              let view = entry.view else {
            lcSetGoLog("bringToFront FAIL uuid=\(uuid)")
            return
        }
        entry.lastUsed = Date()
        // PiP 先停 (探针确认 PiPManager.shared/isPiPWithDecoratedVC:/stopPiP)
        if let pipCls = NSClassFromString("PiPManager") as? NSObject.Type,
           pipCls.responds(to: Selector(("shared"))),
           let pip = pipCls.perform(Selector(("shared")))?
               .takeUnretainedValue() as? NSObject,
           let vc = view.perform(Selector(("_viewDelegate")))?
               .takeUnretainedValue() as? NSObject,
           pip.responds(to: Selector(("isPiPWithDecoratedVC:"))),
           (pip.perform(Selector(("isPiPWithDecoratedVC:")), with: vc)?
               .takeUnretainedValue() as? NSNumber)?.boolValue == true,
           pip.responds(to: Selector(("stopPiP"))) {
            _ = pip.perform(Selector(("stopPiP")))
            lcSetGoLog("bringToFront stopPiP name=\(entry.name)")
        }
        let wasHidden = view.isHidden || view.alpha < 0.1
        view.layer.removeAllAnimations()
        view.isHidden = false
        view.superview?.bringSubviewToFront(view)
        // 1.28.25: opening from switcher/desktop
        // showed black/gradient blank with only
        // traffic+quickbar: borrowed-window state
        // (card center, scene-chain alpha 0,
        // corner/z) survived restore. Re-assert
        // full-screen placement + scene chain
        // here regardless of how we got here.
        if let host = view.superview, host.bounds.width > 10 {
            let c = CGPoint(x: host.bounds.midX,
                            y: host.bounds.midY)
            if abs(view.center.x - c.x) > 1
                || abs(view.center.y - c.y) > 1 {
                view.center = c
            }
        }
        view.layer.cornerRadius = 0
        view.layer.zPosition = 0
        view.isUserInteractionEnabled = true
        func showChain(_ v: UIView) {
            for sub in v.subviews {
                if sub.alpha < 1
                    && !NSStringFromClass(type(of: sub))
                        .contains("TrafficCapsule") {
                    sub.alpha = 1
                }
                if sub.isHidden { sub.isHidden = false }
                showChain(sub)
            }
        }
        showChain(view)
        if let vc = view.perform(Selector(("_viewDelegate")))?
            .takeUnretainedValue() as? NSObject {
            _ = lcSetGoWakeScene(vc)
        }
        for delay in [0.3, 0.8] {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + delay) { [weak view] in
                guard let view, !view.isHidden else { return }
                if view.alpha < 1 { view.alpha = 1 }
                showChain(view)
                if let vc = view.perform(
                    Selector(("_viewDelegate")))?
                    .takeUnretainedValue() as? NSObject {
                    _ = lcSetGoWakeScene(vc)
                }
            }
        }
        if wasHidden {
            view.alpha = 0
            view.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            UIView.animate(withDuration: 0.3, delay: 0,
                           usingSpringWithDamping: 1,
                           initialSpringVelocity: 0,
                           options: [.curveEaseInOut]) {
                view.alpha = 1
                view.transform = .identity
            }
        } else {
            view.alpha = 1
            view.transform = .identity
        }
        // ZC: switching minimizes the other windows
        // (minimizeAllWindowsWithoutAnimation), so
        // their dock icons dim + dot drops. LC has
        // no such entry; replicate minimizeWindow's
        // end state directly, no zoom animation.
        var minimizedOthers = 0
        for other in entries where other.uuid != uuid {
            guard let ov = other.view, !ov.isHidden,
                  ov.alpha > 0.1 else { continue }
            ov.layer.removeAllAnimations()
            ov.isHidden = true
            ov.alpha = 0
            ov.transform = .identity
            ov.superview?.sendSubviewToBack(ov)
            minimizedOthers += 1
        }
        lcSetGoLog("bringToFront name=\(entry.name) wasHidden=\(wasHidden) minimizedOthers=\(minimizedOthers)")
        LCSetGoNewUI.syncBarNow()
        // Jonny: tapping a quick-bar icon brings the
        // window-control buttons up on that app.
        if let vc = view.perform(Selector(("_viewDelegate")))?
            .takeUnretainedValue() as? UIViewController {
            LCSetGoTrafficLights.reveal(vc, why: "quickBarTap")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                LCSetGoTrafficLights.reveal(vc, why: "quickBarTapRetry")
            }
        }
    }

    static func close(uuid: String) {
        guard let entry = entries.first(where: { $0.uuid == uuid }),
              let view = entry.view,
              let vc = view.perform(Selector(("_viewDelegate")))?
                  .takeUnretainedValue() as? UIViewController,
              vc.responds(to: Selector(("closeWindow"))) else {
            lcSetGoLog("close FAIL uuid=\(uuid)")
            return
        }
        lcSetGoLog("close app name=\(entry.name) no-curl")
        // Jonny: ALL exits no curl -- quick-bar
        // long-press icon and switcher swipe-up
        // land here. Hide in place first (never
        // detach: host cleanup / green dot), the
        // host CurlUp then plays off-screen.
        view.layer.removeAllAnimations()
        view.alpha = 0
        view.isHidden = true
        _ = vc.perform(Selector(("closeWindow")))
    }

    /// 图标: 自家扫描 Applications + LCAppInfo
    /// iconIsDarkIcon: (探针确认存在)。查不到 nil,
    /// UI 用首字母占位, 绝不崩。
    static func icon(name: String, uuid: String) -> UIImage? {
        if let cached = iconCache[name] { return cached }
        guard let cls = NSClassFromString("LCAppInfo") as? NSObject.Type
        else { return nil }
        var roots: [String] = []
        if let docs = FileManager.default.urls(
            for: .documentDirectory, in: .userDomainMask).first {
            roots.append(docs.appendingPathComponent("Applications").path)
        }
        if let shared = NSClassFromString("LCSharedUtils") as? NSObject.Type,
           shared.responds(to: Selector(("appGroupPath"))),
           let url = shared.perform(Selector(("appGroupPath")))?
               .takeUnretainedValue() as? URL {
            roots.append(url.appendingPathComponent(
                "LiveContainer/Applications").path)
        }
        for root in roots {
            guard let dirs = try? FileManager.default
                .contentsOfDirectory(atPath: root) else { continue }
            for dir in dirs where dir.hasSuffix(".app") {
                let path = root + "/" + dir
                guard let info = cls.perform(
                        Selector(("alloc")))?
                        .takeUnretainedValue() as? NSObject,
                      info.responds(to: Selector(("initWithBundlePath:"))),
                      let inited = info.perform(
                        Selector(("initWithBundlePath:")), with: path)?
                        .takeUnretainedValue() as? NSObject,
                      inited.responds(to: Selector(("displayName"))),
                      let display = inited.perform(
                        Selector(("displayName")))?
                        .takeUnretainedValue() as? String,
                      display == name,
                      inited.responds(to: Selector(("iconIsDarkIcon:")))
                else { continue }
                typealias Fn = @convention(c) (NSObject, Selector, Bool) -> UIImage?
                guard let method = class_getInstanceMethod(
                    type(of: inited), Selector(("iconIsDarkIcon:")))
                else { continue }
                let icon = unsafeBitCast(
                    method_getImplementation(method), to: Fn.self)(
                    inited, Selector(("iconIsDarkIcon:")), false)
                if let icon {
                    iconCache[name] = icon
                    return icon
                }
            }
        }
        return nil
    }


    private static var installed = false
    private static weak var manager: NSObject?

    /// Manager captured from the add/remove hooks, for
    /// the window sweeps. Never perform `shared`:
    /// creating it early force-unwraps the key window
    /// (its init), and the bare-name lookup those
    /// sweeps used never resolved anyway (1.10.1).
    static var capturedManager: NSObject? { manager }

    /// Swift @objc class runtime name is module-
    /// qualified; the bare name never resolves (the
    /// 1.2.0/1.5.0 "manager class not found" device
    /// log, repeated in 1.10.0). Qualified first.
    static func managerClass() -> AnyClass? {
        NSClassFromString("LiveContainerSwiftUI.MultitaskDockManager")
            ?? NSClassFromString("MultitaskDockManager")
    }
    private static var runningUUIDs = Set<String>()
    /// 1.16.0: uuid -> displayName from the add
    /// hook (remove carries only the uuid), for the
    /// App-grid running dot.
    private static var runningNamesByUUID: [String: String] = [:]
    static var runningNames: Set<String> {
        // 1.28.30: union live entries. Switcher
        // normalize/guard can churn host
        // remove/add: remove clears the name
        // map, discoverExisting re-adds the
        // entry (quick bar back) but never the
        // name -> green dot gone while app
        // still running (Jonny 1.28.29).
        // Entries with a live hosted view are
        // running by definition; pruned/gone
        // views drop out here too.
        var names = Set(runningNamesByUUID.values)
        for entry in entries
        where entry.view != nil
            && entry.view?.superview != nil {
            names.insert(entry.name)
        }
        return names
    }

    /// The dock's hosting view, captured when found
    /// in the key window (1.15.0). Weak: host owns it.
    private static weak var dockView: UIView?
    private static var dockViewLogged = false
    private static var originalAddIMP: IMP?
    private static var originalRemoveIMP: IMP?
    private static var originalShowIMP: IMP?
    private static var originalHideIMP: IMP?
    private static var originalShowFromHiddenIMP: IMP?
    private static var originalToggleVisibilityIMP: IMP?

    private static let addSel = Selector(("addRunningApp:appUUID:view:"))
    private static let removeSel = Selector(("removeRunningApp:"))
    private static let showSel = Selector(("showDock"))
    private static let hideSel = Selector(("hideDock"))
    private static let showFromHiddenSel = Selector(("showDockFromHidden"))
    private static let toggleVisibilitySel = Selector(("toggleDockVisibility"))

    static func install() {
        guard !installed else { return }
        // All-or-nothing: verify the class and every
        // method before replacing any implementation.
        guard let cls = managerClass(),
              let addMethod = class_getInstanceMethod(cls, addSel),
              let removeMethod = class_getInstanceMethod(cls, removeSel),
              let showMethod = class_getInstanceMethod(cls, showSel),
              let hideMethod = class_getInstanceMethod(cls, hideSel),
              let showFromHiddenMethod = class_getInstanceMethod(cls, showFromHiddenSel),
              let toggleMethod = class_getInstanceMethod(cls, toggleVisibilitySel)
        else {
            lcSetGoLog("quick dock hook skipped: class=\(managerClass().map { NSStringFromClass($0) } ?? "nil") method missing")
            return
        }
        originalAddIMP = method_getImplementation(addMethod)
        originalRemoveIMP = method_getImplementation(removeMethod)
        originalShowIMP = method_getImplementation(showMethod)
        originalHideIMP = method_getImplementation(hideMethod)
        originalShowFromHiddenIMP = method_getImplementation(showFromHiddenMethod)
        originalToggleVisibilityIMP = method_getImplementation(toggleMethod)

        let addBlock: @convention(block) (NSObject, NSString, NSString, UIView?) -> Void = { dock, name, uuid, view in
            LCSetGoQuickDock.manager = dock
            LCSetGoQuickDock.runningUUIDs.insert(uuid as String)
            LCSetGoQuickDock.runningNamesByUUID[uuid as String] = name as String
            if let existing = LCSetGoQuickDock.entries.first(where: { $0.uuid == uuid as String }) {
                existing.name = name as String
                existing.view = view
                existing.lastUsed = Date()
            } else if view != nil {
                LCSetGoQuickDock.entries.append(LCSetGoQuickDock.Entry(uuid: uuid as String, name: name as String, view: view))
            }
            lcSetGoLog("quick dock add captured running=\(LCSetGoQuickDock.runningUUIDs.count) hide=\(LCSetGoQuickDock.hideEnabled)")
            // 1.15.0: the add ALWAYS reaches the host.
            // Suppressing it (1.10.2) emptied the apps
            // list that bringMultitaskViewToFront
            // restores from, so a minimized window
            // could not come back from the App grid.
            // Only the dock view is suppressed, right
            // after the host's async show lands.
            LCSetGoQuickDock.callOriginalAdd(dock, name: name, uuid: uuid, view: view)
            if LCSetGoQuickDock.hideEnabled {
                LCSetGoQuickDock.suppressDockViewSoon(why: "add")
            }
            LCSetGoNewUI.appAdded()
        }
        method_setImplementation(addMethod, imp_implementationWithBlock(addBlock))

        let removeBlock: @convention(block) (NSObject, NSString) -> Void = { dock, uuid in
            LCSetGoQuickDock.manager = dock
            LCSetGoQuickDock.runningUUIDs.remove(uuid as String)
            LCSetGoQuickDock.runningNamesByUUID[uuid as String] = nil
            LCSetGoQuickDock.entries.removeAll { $0.uuid == uuid as String }
            LCSetGoQuickDock.callOriginalRemove(dock, uuid: uuid)
            if LCSetGoQuickDock.hideEnabled,
               !LCSetGoQuickDock.runningUUIDs.isEmpty {
                LCSetGoQuickDock.suppressDockViewSoon(why: "remove")
            }
            LCSetGoNewUI.appRemoved()
        }
        method_setImplementation(removeMethod, imp_implementationWithBlock(removeBlock))

        // ObjC-dispatch callers only (Swift-internal
        // calls bypass these); swallow revival while
        // the switch is on.
        let showBlock: @convention(block) (NSObject) -> Void = { dock in
            LCSetGoQuickDock.manager = dock
            guard !LCSetGoQuickDock.hideEnabled else {
                lcSetGoLog("quick dock showDock suppressed")
                LCSetGoQuickDock.suppressDockViewSoon(why: "showDock")
                return
            }
            LCSetGoQuickDock.callOriginalShow(dock)
        }
        method_setImplementation(showMethod, imp_implementationWithBlock(showBlock))

        let showFromHiddenBlock: @convention(block) (NSObject) -> Void = { dock in
            LCSetGoQuickDock.manager = dock
            guard !LCSetGoQuickDock.hideEnabled else {
                lcSetGoLog("quick dock showDockFromHidden suppressed")
                LCSetGoQuickDock.suppressDockViewSoon(why: "showDockFromHidden")
                return
            }
            LCSetGoQuickDock.callOriginalShowFromHidden(dock)
        }
        method_setImplementation(
            showFromHiddenMethod, imp_implementationWithBlock(showFromHiddenBlock))

        let toggleBlock: @convention(block) (NSObject) -> Void = { dock in
            LCSetGoQuickDock.manager = dock
            guard !LCSetGoQuickDock.hideEnabled else {
                lcSetGoLog("quick dock toggleDockVisibility suppressed")
                LCSetGoQuickDock.suppressDockViewSoon(why: "toggleDockVisibility")
                return
            }
            LCSetGoQuickDock.callOriginalToggleVisibility(dock)
        }
        method_setImplementation(toggleMethod, imp_implementationWithBlock(toggleBlock))

        installed = true
        lcSetGoLog("quick dock hook installed class=\(NSStringFromClass(cls)) hide=\(hideEnabled)")
    }

    /// Find the dock's hosting view: showDock adds
    /// it directly to the key window, so it is a
    /// direct subview next to the root VC's view,
    /// narrow (dock width) and tall. Anything else
    /// (alerts live in their own windows, guest
    /// windows inside windowHostingView) does not
    /// match. Fail closed: not found = dock stays
    /// visible, restore unaffected, log once.
    private static func findDockView() -> UIView? {
        if let dockView, dockView.window != nil {
            return dockView
        }
        guard let scene = UIApplication.shared.connectedScenes
                .first(where: { $0 is UIWindowScene }) as? UIWindowScene,
              let window = scene.windows.first(where: { $0.isKeyWindow })
                ?? scene.windows.first else { return nil }
        let rootView = window.rootViewController?.view
        let candidates = window.subviews.filter { v in
            v !== rootView
                && v.frame.width >= 40 && v.frame.width <= 200
                && v.frame.height >= 60
                && !(v is LCSetGoTrafficCapsule)
        }
        // Prefer a hosting-controller view at an edge.
        let found = candidates.first {
            NSStringFromClass(type(of: $0)).contains("HostingController")
        } ?? (candidates.count == 1 ? candidates.first : nil)
        if let found {
            dockView = found
            if !dockViewLogged {
                dockViewLogged = true
                lcSetGoLog("quick dock view found class=\(NSStringFromClass(type(of: found))) frame=\(found.frame)")
            }
        } else if hideEnabled, !runningUUIDs.isEmpty, !dockViewLogged {
            dockViewLogged = true
            lcSetGoLog("quick dock view not found candidates=\(candidates.map { NSStringFromClass(type(of: $0)) + " \($0.frame)" })")
        }
        return found
    }

    /// Instant suppression, no fade: remove the
    /// host's show animation and hide in the same
    /// main-queue turn it lands, before it can
    /// render a visible frame (hideDock's 0.3s
    /// fade was the 1.10.1 flash).
    private static func suppressDockViewNow(why: String) {
        guard hideEnabled, let view = findDockView() else { return }
        view.layer.removeAllAnimations()
        view.alpha = 0
        view.isHidden = true
        view.isUserInteractionEnabled = false
    }

    /// Host show is two main-queue hops after add
    /// (append, then showDock's own async). Land
    /// after both, plus two short belts for the
    /// animation window. Switch re-checked each
    /// time so flipping off inside wins.
    private static func suppressDockViewSoon(why: String) {
        DispatchQueue.main.async {
            DispatchQueue.main.async {
                suppressDockViewNow(why: why)
            }
        }
        for delay in [0.05, 0.35] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                suppressDockViewNow(why: why)
            }
        }
    }

    /// 0.7s tick backstop (capsule controller):
    /// keep the dock view suppressed while the
    /// switch is on; if it flips off, never leave
    /// our hidden flag behind (host only ever
    /// fades alpha, hidden=true is ours).
    static func tick() {
        guard installed else { return }
        if hideEnabled {
            if !runningUUIDs.isEmpty {
                suppressDockViewNow(why: "tick")
            }
        } else if let view = dockView, view.isHidden {
            view.isHidden = false
            view.isUserInteractionEnabled = true
            if !runningUUIDs.isEmpty {
                view.alpha = 1
            }
            lcSetGoLog("quick dock view restored by tick")
        }
    }

    /// Switch flipped in the panel: hide or restore
    /// the dock view right away. The host list is
    /// never touched either way (1.15.0).
    static func switchFlipped() {
        guard installed, let dock = manager else {
            lcSetGoLog("quick dock switch=\(hideEnabled) manager not captured yet, applies on next app open")
            return
        }
        lcSetGoLog("quick dock switch=\(hideEnabled) running=\(runningUUIDs.count)")
        if hideEnabled {
            suppressDockViewNow(why: "switchOn")
            suppressDockViewSoon(why: "switchOn")
        } else {
            if let view = findDockView() {
                view.layer.removeAllAnimations()
                view.isHidden = false
                view.isUserInteractionEnabled = true
                if !runningUUIDs.isEmpty {
                    view.alpha = 1
                    view.transform = .identity
                }
            }
            if !runningUUIDs.isEmpty {
                callOriginalShow(dock)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak dock] in
                    guard let dock, !hideEnabled,
                          !runningUUIDs.isEmpty else { return }
                    callOriginalShow(dock)
                    if let view = findDockView() {
                        view.isHidden = false
                        view.alpha = 1
                    }
                }
            }
        }
    }

    private static func callOriginalAdd(
        _ dock: NSObject, name: NSString, uuid: NSString, view: UIView?
    ) {
        guard let originalAddIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector, NSString, NSString, UIView?) -> Void
        unsafeBitCast(originalAddIMP, to: Fn.self)(dock, addSel, name, uuid, view)
    }

    private static func callOriginalRemove(_ dock: NSObject, uuid: NSString) {
        guard let originalRemoveIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector, NSString) -> Void
        unsafeBitCast(originalRemoveIMP, to: Fn.self)(dock, removeSel, uuid)
    }

    private static func callOriginalShow(_ dock: NSObject) {
        guard let originalShowIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector) -> Void
        unsafeBitCast(originalShowIMP, to: Fn.self)(dock, showSel)
    }

    private static func callOriginalHide(_ dock: NSObject) {
        guard let originalHideIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector) -> Void
        unsafeBitCast(originalHideIMP, to: Fn.self)(dock, hideSel)
    }

    private static func callOriginalShowFromHidden(_ dock: NSObject) {
        guard let originalShowFromHiddenIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector) -> Void
        unsafeBitCast(originalShowFromHiddenIMP, to: Fn.self)(dock, showFromHiddenSel)
    }

    private static func callOriginalToggleVisibility(_ dock: NSObject) {
        guard let originalToggleVisibilityIMP else { return }
        typealias Fn = @convention(c) (NSObject, Selector) -> Void
        unsafeBitCast(originalToggleVisibilityIMP, to: Fn.self)(dock, toggleVisibilitySel)
    }
}

// MARK: - 红绿灯 (1.4.0)
//
// zContainer's window-controls capsule over a guest
// window's top-left corner, copied with ZC's own numbers
// (MultitaskSupport/DecoratedAppSceneViewController.m):
//   iPhone open metrics: origin 12,10, size 80x32,
//     dots 18, pitch 24, inset 7 (pad: 10,10, 116x44,
//     dots 26, pitch 35.5, inset 9.5)
//   bright colors: red 1/.045/.096, yellow 1/.79/0,
//     green 0/.794/.281; Liquid Glass capsule (iOS 26+,
//     thin material below); touch slop 12, nearest dot
//     wins a tap
//   reveal: fade in 0.2, stay 5s, fade out 0.3; each
//     reveal restarts the count (generation counter)
//   placement over a window reaching the screen top:
//     y = statusBarHeight - 2 + origin.y in screen
//     coordinates (ZC's status-bar clearance), x =
//     safe-area leading + origin.x
//   status-bar tap: leading (clock) half reveals and
//     consumes, other half passes through so the guest
//     still scrolls to top (ZC VirtualWindowsHostView
//     handleStatusBarTapAction + xPosition check)
//
// Set differences, all Jonny's calls: the capsule is
// always in its open form (no closed mini-dot state —
// "打开app，显示在左上角，5秒隐藏，点击左上角时间
// 出现"), red closes the guest window via the host's
// closeWindow; since 1.14.0 yellow/green call the
// host's minimizeWindow/maximizeWindow on virtual
// windows (ZC semantics), placeholders only on
// native/classic (no window there). Since 1.8.0 it has its own
// 窗口控制按钮 switch (default off), unbound from
// 隐藏窗口栏: on = every window carries the lights,
// including native-window guests (no Decorated shell:
// AppSceneViewController found via the scene's
// LCStatusBarManager.nativeWindowViewController, red
// = terminate + scene-session destruction, clock tap
// via LCStatusBarManager.handleTapAction:).
//
// Guest windows are found the same way 隐藏窗口栏 finds
// them (hosting view subviews' _viewDelegate + VC tree).
// Reveal triggers: window first seen visible, hidden ->
// visible, alpha 0 -> 1 (minimize restore), becoming
// the frontmost visible window, plus a hook on the
// host init so a fresh window reveals without waiting
// for the 0.7s tick. Any host lookup failure fails
// closed: no capsule, no hook, LC runs as stock.
final class LCSetGoTrafficCapsule: UIView {
    var onDot: ((Int) -> Void)?
    private var dots: [UIButton] = []

    /// 1.15.0 (Jonny): single-window (classic guest)
    /// and native windows cannot minimize or switch
    /// windows, so yellow/green are gray + disabled
    /// there; red unchanged. Virtual windows keep
    /// full color.
    init(frame: CGRect, grayYellowGreen: Bool = false) {
        super.init(frame: frame)
        // zContainer verbatim: regular glass, NOT interactive
        // (1.8.1 — interactive glass carries a fill tint that
        // read as color fill on device; zContainer never sets
        // it). Capsule corner configuration like zContainer.
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) {
            effect = UIGlassEffect(style: .regular)
        } else {
            effect = UIBlurEffect(style: .systemThinMaterial)
        }
        let blur = UIVisualEffectView(effect: effect)
        blur.isUserInteractionEnabled = false
        if #available(iOS 26.0, *) {
            blur.cornerConfiguration = .capsule()
        } else {
            blur.layer.cornerRadius = frame.height / 2
            blur.layer.cornerCurve = .continuous
            blur.clipsToBounds = true
        }
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blur.frame = bounds
        addSubview(blur)

        // ZC's bright (open) colors, verbatim; gray
        // pair where minimize/maximize do not exist.
        let gray = UIColor(white: 0.45, alpha: 1)
        let colors = [
            UIColor(red: 1.000, green: 0.045, blue: 0.096, alpha: 1),
            grayYellowGreen ? gray
                : UIColor(red: 1.000, green: 0.790, blue: 0.000, alpha: 1),
            grayYellowGreen ? gray
                : UIColor(red: 0.000, green: 0.794, blue: 0.281, alpha: 1),
        ]
        let labels = ["关闭", "最小化", "最大化"]
        for index in 0..<3 {
            let dot = UIButton(type: .custom)
            dot.tag = index
            dot.backgroundColor = colors[index]
            dot.layer.cornerCurve = .continuous
            dot.accessibilityLabel = labels[index]
            if grayYellowGreen, index > 0 {
                dot.isEnabled = false
                dot.accessibilityLabel = labels[index] + "（不可用）"
            }
            dot.addAction(UIAction { [weak self] _ in
                self?.onDot?(index)
            }, for: .primaryActionTriggered)
            addSubview(dot)
            dots.append(dot)
        }
        accessibilityLabel = "窗口控制按钮"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("unused") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let m = LCSetGoTrafficLights.metrics
        for dot in dots {
            let x = m.inset + CGFloat(dot.tag) * m.pitch
            dot.frame = CGRect(x: x, y: (bounds.height - m.dot) / 2,
                               width: m.dot, height: m.dot)
            dot.layer.cornerRadius = m.dot / 2
        }
    }

    /// ZC: touches count a little past the edges, and a
    /// tap goes to the nearest dot (they are small).
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -12, dy: -12).contains(point)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha >= 0.01, isUserInteractionEnabled,
              self.point(inside: point, with: event) else {
            return super.hitTest(point, with: event)
        }
        return dots.min {
            hypot(point.x - $0.center.x, point.y - $0.center.y)
                < hypot(point.x - $1.center.x, point.y - $1.center.y)
        } ?? super.hitTest(point, with: event)
    }
}

enum LCSetGoTrafficLights {
    /// Own switch since 1.8.0 (Jonny): 窗口控制按钮,
    /// unbound from 隐藏窗口栏. On = every guest
    /// window (virtual, native, single) carries the
    /// lights. Default off.
    static let defaultsKey = "LCSetGoWindowControls"
    /// App-group suite shared host<->guest, via the
    /// host's own helper; nil fails closed.
    static func sharedDefaults() -> UserDefaults? {
        if let cls = NSClassFromString("LCSharedUtils") as? NSObject.Type,
           cls.responds(to: Selector(("appGroupID"))),
           let gid = cls.perform(Selector(("appGroupID")))?
               .takeUnretainedValue() as? String,
           let suite = UserDefaults(suiteName: gid) {
            return suite
        }
        let sel = Selector(("lcSharedDefaults"))
        if UserDefaults.responds(to: sel) {
            return UserDefaults.perform(sel)?.takeUnretainedValue() as? UserDefaults
        }
        return nil
    }

    static func multitaskModeForLog() -> Int {
        sharedDefaults()?.integer(forKey: "LCMultitaskMode") ?? -1
    }

    static var enabled: Bool {
        // Shared (app-group) first: a classic guest reads
        // the host's switch there; standard defaults in a
        // guest are the guest's own. Host mirrors on flip
        // and on start.
        if let shared = sharedDefaults(),
           shared.object(forKey: defaultsKey) != nil {
            return shared.bool(forKey: defaultsKey)
        }
        return UserDefaults.standard.bool(forKey: defaultsKey)
    }

    static func mirrorSwitchToShared() {
        sharedDefaults()?.set(
            UserDefaults.standard.bool(forKey: defaultsKey),
            forKey: defaultsKey)
    }

    /// ZC open metrics enlarged proportionally ~15%
    /// (Jonny 2026-12-31: 窗口控制按钮有点小, 等比放大).
    struct Metrics {
        let origin: CGPoint
        let size: CGSize
        let dot: CGFloat
        let pitch: CGFloat
        let inset: CGFloat
    }
    static var metrics: Metrics {
        UIDevice.current.userInterfaceIdiom == .phone
            ? Metrics(origin: CGPoint(x: 12, y: 10),
                      size: CGSize(width: 92, height: 36),
                      dot: 20, pitch: 27, inset: 8)
            : Metrics(origin: CGPoint(x: 10, y: 10),
                      size: CGSize(width: 132, height: 50),
                      dot: 30, pitch: 40, inset: 11)
    }

    private final class WindowState {
        weak var vc: UIViewController?
        weak var capsule: LCSetGoTrafficCapsule?
        var generation = 0
        var wasVisible = false
        var wasFrontmost = false
    }
    private static var states: [ObjectIdentifier: WindowState] = [:]
    private static var installed = false

    static func install() {
        guard !installed else { return }
        installed = true
        // 1.7.0: drop the removed switch's key.
        UserDefaults.standard.removeObject(forKey: "LCSetGoTrafficLights")
        hookGuestInit()
        hookNativeGuestAppear()
        hookStatusBarTap()
        hookNativeStatusBarTap()
        mirrorSwitchToShared()
        lcSetGoLog("traffic lights installed on=\(enabled)")
    }

    /// Fresh guest window: attach + reveal as soon as its
    /// view is in the hierarchy, no tick wait.
    private static func hookGuestInit() {
        let sel = Selector(("initWindowName:bundleId:dataUUID:rootVC:"))
        guard let cls = NSClassFromString("DecoratedAppSceneViewController"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("traffic lights: guest init hook skipped (not found)")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c) (NSObject, Selector, NSString,
                                       NSString, NSString,
                                       UIViewController) -> NSObject?
        let block: @convention(block) (NSObject, NSString, NSString,
                                       NSString, UIViewController)
            -> NSObject? = { obj, name, bundle, uuid, root in
            let result = unsafeBitCast(original, to: Fn.self)(
                obj, sel, name, bundle, uuid, root)
            if let vc = result as? UIViewController {
                for delay in [0.1, 0.6] {
                    DispatchQueue.main.asyncAfter(
                        deadline: .now() + delay) {
                        if vc.viewIfLoaded?.window != nil {
                            reveal(vc, why: "open")
                        }
                    }
                }
            }
            return result
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    /// Tap on the clock's half of the status bar reveals
    /// the frontmost guest's capsule and consumes the
    /// tap; the other half (or switch off, or no visible
    /// guest) goes to the original handler so the guest
    /// still scrolls to top. ZC's exact route.
    private static func hookStatusBarTap() {
        let sel = Selector(("handleStatusBarTapAction:"))
        guard let cls = NSClassFromString("VirtualWindowsHostView"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("traffic lights: status bar tap hook skipped (not found)")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c) (NSObject, Selector, UIAction) -> Bool
        let block: @convention(block) (NSObject, UIAction) -> Bool = { obj, action in
            if enabled, let front = frontmostGuest() {
                // xPosition is private; without it, any tap
                // reveals (ZC's fallback).
                var leading = true
                if action.responds(to: Selector(("xPosition"))),
                   let x = action.value(forKey: "xPosition") as? NSNumber,
                   let width = front.viewIfLoaded?.window?.bounds.width {
                    leading = x.doubleValue < Double(width) / 2
                }
                if leading {
                    reveal(front, why: "statusBarTap")
                    return true
                }
            }
            return unsafeBitCast(original, to: Fn.self)(obj, sel, action)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    /// Native-window clock tap: LCStatusBarManager is
    /// the top entry; with a native guest it forwards
    /// to that VC, otherwise to the virtual host (whose
    /// own hook above handles it). Only intercept the
    /// native case: leading half reveals, rest passes.
    private static func hookNativeStatusBarTap() {
        let sel = Selector(("handleTapAction:"))
        guard let cls = NSClassFromString("LCStatusBarManager"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("traffic lights: native status bar tap hook skipped (not found)")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c) (NSObject, Selector, UIAction) -> Void
        let block: @convention(block) (NSObject, UIAction) -> Void = { obj, action in
            if enabled,
               obj.responds(to: Selector(("nativeWindowViewController"))),
               let native = obj.value(forKey: "nativeWindowViewController")
                   as? UIViewController,
               isVisible(native) {
                var leading = true
                if action.responds(to: Selector(("xPosition"))),
                   let x = action.value(forKey: "xPosition") as? NSNumber,
                   let width = native.viewIfLoaded?.window?.bounds.width {
                    leading = x.doubleValue < Double(width) / 2
                }
                if leading {
                    reveal(native, why: "nativeStatusBarTap")
                    return
                }
            }
            unsafeBitCast(original, to: Fn.self)(obj, sel, action)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    static func isNativeWindow(_ vc: UIViewController) -> Bool {
        // Suffix match for module-prefixed names, but
        // DecoratedAppSceneViewController also ends in
        // AppSceneViewController — 1.8.1 missed the
        // exclusion, so virtual guests took the native
        // red path (terminate not found on device).
        let name = NSStringFromClass(type(of: vc))
        return name.hasSuffix("AppSceneViewController")
            && !name.hasSuffix("DecoratedAppSceneViewController")
    }

    /// Native guests seen via the viewDidAppear hook
    /// (weak: entries die with their VC). Scan
    /// discovery alone missed the native window on
    /// device (scenes stayed 1, no candidate), so the
    /// guest registers itself the moment it appears.
    private static let nativeGuests =
        NSHashTable<UIViewController>.weakObjects()

    private static func hookNativeGuestAppear() {
        let sel = Selector(("viewDidAppear:"))
        guard let cls = NSClassFromString("AppSceneViewController"),
              let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("traffic lights: native appear hook skipped (not found)")
            return
        }
        let original = method_getImplementation(method)
        typealias Fn = @convention(c) (NSObject, Selector, Bool) -> Void
        let block: @convention(block) (NSObject, Bool) -> Void = { obj, animated in
            unsafeBitCast(original, to: Fn.self)(obj, sel, animated)
            // Fail closed: only a real native guest VC.
            // 1.8.2 crashed because this hook landed on
            // UIViewController itself (AppSceneVC does
            // not override viewDidAppear:) and every VC
            // was treated as a guest.
            guard let vc = obj as? UIViewController,
                  isNativeWindow(vc) else { return }
            // Virtual guests embed an AppSceneVC under a
            // Decorated shell; only standalone = native.
            var parent = vc.parent
            while let p = parent {
                if NSStringFromClass(type(of: p))
                    .hasSuffix("DecoratedAppSceneViewController") { return }
                parent = p.parent
            }
            if !nativeGuests.contains(vc) {
                nativeGuests.add(vc)
                lcSetGoLog("traffic lights native guest appeared title=\(vc.title ?? "?") scene=\(vc.viewIfLoaded?.window?.windowScene != nil)")
            }
            reveal(vc, why: "nativeOpen")
        }
        let imp = imp_implementationWithBlock(block)
        // AppSceneVC does not override viewDidAppear:,
        // so `method` is UIViewController's — replacing
        // it would hook every VC in the app (the 1.8.2
        // crash loop). Add the override to the subclass
        // only; fall back to replacing only when the
        // class implements the method itself.
        var count: UInt32 = 0
        let methods = class_copyMethodList(cls, &count)
        var own = false
        if let methods {
            for i in 0..<Int(count) where method_getName(methods[i]) == sel {
                own = true
            }
            free(methods)
        }
        if own {
            method_setImplementation(method, imp)
            lcSetGoLog("traffic lights native appear hook replaced own method")
        } else if class_addMethod(cls, sel, imp,
                                  method_getTypeEncoding(method)) {
            lcSetGoLog("traffic lights native appear hook added to subclass")
        } else {
            lcSetGoLog("traffic lights native appear hook skipped (add failed)")
        }
    }

    private static var lastScanSignature = ""

    /// All guest window VCs, hosting view first (its
    /// subview order is the window stacking order).
    private static func guestWindows() -> [UIViewController] {
        var found: [UIViewController] = []
        var seen = Set<ObjectIdentifier>()
        func add(_ vc: UIViewController?) {
            guard let vc, seen.insert(ObjectIdentifier(vc)).inserted else { return }
            let name = NSStringFromClass(type(of: vc))
            guard name.hasSuffix("DecoratedAppSceneViewController")
                    || name.hasSuffix("AppSceneViewController") else { return }
            // Virtual guests embed an AppSceneVC; only
            // count it standalone (native window), never
            // double-attach inside a Decorated shell.
            if name.hasSuffix("AppSceneViewController"),
               !name.hasSuffix("DecoratedAppSceneViewController") {
                var parent = vc.parent
                while let p = parent {
                    if NSStringFromClass(type(of: p))
                        .hasSuffix("DecoratedAppSceneViewController") { return }
                    parent = p.parent
                }
            }
            found.append(vc)
        }
        // Captured manager only (1.10.1, see window-bar
        // sweep): never perform `shared`.
        if let manager = LCSetGoQuickDock.capturedManager,
           let hosting = manager.value(forKey: "windowHostingView") as? UIView {
            for sub in hosting.subviews {
                add(sub.perform(Selector(("_viewDelegate")))?
                    .takeUnretainedValue() as? UIViewController)
            }
        }
        func collect(_ vc: UIViewController) {
            add(vc)
            vc.children.forEach(collect)
            if let presented = vc.presentedViewController {
                collect(presented)
            }
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            // Native guest entry point (host stores it on
            // the scene's status bar manager).
            if let manager = windowScene.statusBarManager as NSObject?,
               manager.responds(to: Selector(("nativeWindowViewController"))) {
                add(manager.value(forKey: "nativeWindowViewController")
                    as? UIViewController)
            }
            for window in windowScene.windows {
                if let root = window.rootViewController { collect(root) }
                // 1.8.1: SwiftUI representable guests may
                // not sit in the child-VC tree; scan the
                // view tree for their delegate VC too.
                func scanViews(_ view: UIView) {
                    if view.responds(to: Selector(("_viewDelegate"))) {
                        add(view.perform(Selector(("_viewDelegate")))?
                            .takeUnretainedValue() as? UIViewController)
                    }
                    view.subviews.forEach(scanViews)
                }
                scanViews(window)
            }
        }
        for vc in nativeGuests.allObjects { add(vc) }
        // Diagnostic (1.8.1/1.8.2, native window missed
        // on device): log only when the scan result
        // changes, with per-scene root VC + nativeVC.
        var sceneDetail: [String] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else {
                sceneDetail.append("nonWindow")
                continue
            }
            let roots = windowScene.windows.map {
                $0.rootViewController.map {
                    NSStringFromClass(type(of: $0))
                } ?? "nil"
            }.joined(separator: "+")
            var native = "?"
            if let manager = windowScene.statusBarManager as NSObject?,
               manager.responds(to: Selector(("nativeWindowViewController"))) {
                native = manager.value(forKey: "nativeWindowViewController") == nil
                    ? "nil" : "set"
            }
            sceneDetail.append("[\(roots) nativeVC=\(native)]")
        }
        let signature = "scenes=\(UIApplication.shared.connectedScenes.count) "
            + sceneDetail.joined(separator: " ")
            + " enabled=\(enabled) candidates=["
            + found.map {
                "\(NSStringFromClass(type(of: $0)))"
                    + ":\(isVisible($0) ? "visible" : "hidden")"
            }.joined(separator: ",") + "]"
        if signature != lastScanSignature {
            lastScanSignature = signature
            lcSetGoLog("traffic lights scan \(signature)")
        }
        return found
    }

    private static func isVisible(_ vc: UIViewController) -> Bool {
        guard let view = vc.viewIfLoaded, view.window != nil,
              !view.isHidden, view.alpha > 0.05 else { return false }
        return true
    }

    private static func frontmostGuest() -> UIViewController? {
        guestWindows().last(where: isVisible)
    }

    /// 0.7s tick from the capsule controller: attach to
    /// new windows, reveal on open / restore / becoming
    /// frontmost, keep placement and stacking fresh,
    /// drop state for windows that are gone.
    static func tick() {
        // Jonny 1.28.8: no traffic-light capsule
        // inside the app switcher. Borrowed windows
        // read visible, so the tick would re-reveal
        // capsules over the cards; hide and stand
        // down until the deck closes.
        if LCSetGoNewUI.switcherOpen {
            for (_, state) in states {
                state.capsule?.isHidden = true
                state.capsule?.alpha = 0
            }
            return
        }
        let windows = guestWindows()
        let front = windows.last(where: isVisible)
        var alive = Set<ObjectIdentifier>()
        for vc in windows {
            let id = ObjectIdentifier(vc)
            alive.insert(id)
            let visible = isVisible(vc)
            let state = states[id] ?? {
                let s = WindowState()
                s.vc = vc
                states[id] = s
                return s
            }()
            guard enabled else {
                state.capsule?.isHidden = true
                state.wasVisible = visible
                state.wasFrontmost = vc === front
                continue
            }
            if visible {
                let capsule = attachIfNeeded(vc, state: state)
                place(capsule, in: vc)
                capsule.superview?.bringSubviewToFront(capsule)
                if !state.wasVisible || state.generation == 0 {
                    // generation 0 = never revealed (missed
                    // transition, e.g. native scene found
                    // already visible): reveal once.
                    reveal(vc, why: "visible")
                } else if vc === front && !state.wasFrontmost {
                    reveal(vc, why: "frontmost")
                }
            } else {
                state.capsule?.isHidden = true
            }
            state.wasVisible = visible
            state.wasFrontmost = vc === front
        }
        states = states.filter { alive.contains($0.key) && $0.value.vc != nil }
    }

    private static func attachIfNeeded(
        _ vc: UIViewController, state: WindowState
    ) -> LCSetGoTrafficCapsule {
        // Native guest: attach to its window top level
        // (1.8.1) so guest presenter layers inside the
        // VC view can never cover the capsule. Virtual
        // guests keep attaching to the shell view.
        let host: UIView? = isNativeWindow(vc)
            ? (vc.viewIfLoaded?.window ?? vc.viewIfLoaded)
            : vc.viewIfLoaded
        if let capsule = state.capsule, capsule.superview === host {
            return capsule
        }
        state.capsule?.removeFromSuperview()
        let capsule = LCSetGoTrafficCapsule(
            frame: CGRect(origin: .zero, size: metrics.size),
            grayYellowGreen: isNativeWindow(vc))
        capsule.isHidden = true
        capsule.alpha = 0
        capsule.onDot = { [weak vc] index in
            guard let vc else { return }
            dotTapped(index, in: vc)
        }
        host?.addSubview(capsule)
        state.capsule = capsule
        lcSetGoLog("traffic lights attached window=\(vc.title ?? "?")")
        return capsule
    }

    /// ZC placement: over a window reaching the screen
    /// top, screen y = statusBarHeight - 2 + origin.y,
    /// x = safe-area leading + origin.x; a floating
    /// window just gets origin inside itself. Converted
    /// into the guest view's coordinates either way.
    private static func place(_ capsule: LCSetGoTrafficCapsule,
                              in vc: UIViewController) {
        guard let view = vc.viewIfLoaded else { return }
        let m = metrics
        var frame = CGRect(origin: m.origin, size: m.size)
        if let window = view.window {
            // Native capsule lives on the window itself:
            // its frame is already in window coordinates.
            let originInWindow = capsule.superview === window
                ? CGPoint.zero
                : view.convert(CGPoint.zero, to: window)
            // isMaximized exists only on the Decorated
            // shell; KVC for it on a native AppSceneVC
            // would throw.
            // Only the Decorated shell has isMaximized;
            // KVC for it on any other VC throws (1.8.2).
            let maximized = NSStringFromClass(type(of: vc))
                .hasSuffix("DecoratedAppSceneViewController")
                && (vc.value(forKey: "isMaximized") as? NSNumber)?.boolValue == true
            let reachesTop = originInWindow.y < 1 || maximized
            if reachesTop {
                let statusHeight = window.windowScene?
                    .statusBarManager?.statusBarFrame.height ?? 0
                let screenY = max(statusHeight - 2, 0) + m.origin.y
                frame.origin.y = max(m.origin.y, screenY - originInWindow.y)
                let screenX = window.safeAreaInsets.left + m.origin.x
                frame.origin.x = max(m.origin.x, screenX - originInWindow.x)
            }
        }
        if capsule.frame != frame { capsule.frame = frame }
    }

    /// Show for 5s (ZC reveal: fade in 0.2, fade out
    /// 0.3, generation counter so only the latest
    /// reveal's timer hides).
    static func reveal(_ vc: UIViewController, why: String) {
        // Fail closed: guests only, never host VCs.
        let name = NSStringFromClass(type(of: vc))
        guard enabled, isVisible(vc),
              !LCSetGoNewUI.switcherOpen,
              name.hasSuffix("AppSceneViewController") else { return }
        let id = ObjectIdentifier(vc)
        let state = states[id] ?? {
            let s = WindowState()
            s.vc = vc
            states[id] = s
            return s
        }()
        let capsule = attachIfNeeded(vc, state: state)
        place(capsule, in: vc)
        capsule.superview?.bringSubviewToFront(capsule)
        state.generation += 1
        let generation = state.generation
        capsule.isHidden = false
        UIView.animate(withDuration: 0.2) { capsule.alpha = 1 }
        lcSetGoLog("traffic lights reveal why=\(why) window=\(vc.title ?? "?")")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak vc] in
            guard let vc, let state = states[ObjectIdentifier(vc)],
                  state.generation == generation,
                  let capsule = state.capsule else { return }
            UIView.animate(withDuration: 0.3, animations: {
                capsule.alpha = 0
            }, completion: { _ in
                if state.generation == generation, capsule.alpha == 0 {
                    capsule.isHidden = true
                }
            })
        }
    }

    private static func dotTapped(_ index: Int, in vc: UIViewController,
                                  suppressCurl: Bool = true) {
        switch index {
        case 0:
            if let capsule = states[ObjectIdentifier(vc)]?.capsule {
                capsule.isHidden = true
                capsule.alpha = 0
            }
            if isNativeWindow(vc) {
                // Native: no closeWindow. Terminate the
                // guest, then destroy its scene session
                // (host's own manual-close route), else
                // it lands on the terminated page.
                let session = vc.viewIfLoaded?.window?
                    .windowScene?.session
                let sel = Selector(("terminate"))
                guard vc.responds(to: sel) else {
                    lcSetGoLog("traffic lights red: terminate not found")
                    return
                }
                lcSetGoLog("traffic lights red close native window=\(vc.title ?? "?") no-curl")
                if let guestView = vc.viewIfLoaded {
                    guestView.layer.removeAllAnimations()
                    guestView.alpha = 0
                    guestView.isHidden = true
                }
                _ = vc.perform(sel)
                if let session {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        UIApplication.shared
                            .requestSceneSessionDestruction(
                                session, options: nil) { error in
                                lcSetGoLog("traffic lights scene destruction error=\(error.localizedDescription)")
                            }
                    }
                }
                return
            }
            if suppressCurl, let guestView = vc.viewIfLoaded {
                // Jonny: ALL exits no curl (red dot,
                // close-all). Hide
                // in place (never detach -- that broke
                // host cleanup and left the green dot).
                guestView.layer.removeAllAnimations()
                guestView.alpha = 0
                guestView.isHidden = true
            }
            // Virtual: closeWindow, same method its own
            // window-bar button calls.
            let sel = Selector(("closeWindow"))
            guard vc.responds(to: sel) else {
                lcSetGoLog("traffic lights red: closeWindow not found")
                return
            }
            lcSetGoLog("traffic lights red close window=\(vc.title ?? "?")")
            _ = vc.perform(sel)
        case 1, 2:
            // Yellow/green like ZC (1.14.0): minimize /
            // maximize-restore, the host window bar's
            // own actions on the Decorated shell.
            if isNativeWindow(vc) {
                // Native: own full-screen scene, no
                // window to minimize/maximize and no
                // host entry for either; hiding its
                // window would strand it (dock restore
                // scans virtual views only). Placeholder:
                // restart the 5s only.
                lcSetGoLog("traffic lights dot=\(index) native placeholder, no action")
                reveal(vc, why: "placeholder")
                return
            }
            let sel = Selector((index == 1
                ? "minimizeWindow" : "maximizeWindow"))
            guard vc.responds(to: sel) else {
                lcSetGoLog("traffic lights dot=\(index): \(sel) not found")
                reveal(vc, why: "placeholder")
                return
            }
            if index == 1,
               let capsule = states[ObjectIdentifier(vc)]?.capsule {
                capsule.isHidden = true
                capsule.alpha = 0
            }
            lcSetGoLog("traffic lights dot=\(index) \(index == 1 ? "minimize" : "maximize") window=\(vc.title ?? "?")")
            _ = vc.perform(sel)
            if index == 2 {
                // Maximize toggles; keep the lights up
                // for the 5s so green can toggle back.
                reveal(vc, why: "maximize")
            }
        default:
            reveal(vc, why: "placeholder")
        }
    }

    /// 屏幕悬浮按钮 tap (1.25.0): back to the LC
    /// desktop = minimize every guest window, the
    /// host dock manager's own minimizeAllWindows
    /// when captured; otherwise the window bar's
    /// minimizeWindow per visible virtual guest.
    /// Native guests have no minimize entry (see
    /// dotTapped) — logged, left as-is. Fail closed.
    /// LC 本体页签跳回 App 页 (Jonny): on the
    /// 模块/设置/源 tabs the floating button and
    /// quick-bar home key did nothing visible --
    /// goHome only minimized guests. LC's own
    /// add-on API LCUITweakHelper.selectTab("apps")
    /// (LCUITabSelection), runtime-called, fail
    /// closed when absent.
    static func selectAppsTab() {
        guard let cls = NSClassFromString("LCUITweakHelper"),
              let method = class_getClassMethod(
                  cls, Selector(("selectTab:"))) else {
            lcSetGoLog("go home selectTab unavailable")
            return
        }
        typealias Fn = @convention(c)
            (AnyClass, Selector, NSString) -> Bool
        let ok = unsafeBitCast(
            method_getImplementation(method), to: Fn.self)(
                cls, Selector(("selectTab:")), "apps")
        lcSetGoLog("go home selectTab apps=\(ok)")
    }

    static func goHome() {
        selectAppsTab()
        if let manager = LCSetGoQuickDock.capturedManager {
            let sel = Selector(("minimizeAllWindowsExcept:"))
            if manager.responds(to: sel) {
                lcSetGoLog("floating button go home via minimizeAllWindows")
                _ = manager.perform(sel, with: nil)
                LCSetGoNewUI.syncBarNow()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    LCSetGoNewUI.syncBarNow()
                }
                return
            }
        }
        var minimized = 0
        for vc in guestWindows() where isVisible(vc) {
            if isNativeWindow(vc) {
                lcSetGoLog("floating button go home: native window no minimize, skipped")
                continue
            }
            let sel = Selector(("minimizeWindow"))
            if vc.responds(to: sel) {
                _ = vc.perform(sel)
                minimized += 1
            }
        }
        lcSetGoLog("floating button go home minimized=\(minimized)")
        LCSetGoNewUI.syncBarNow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            LCSetGoNewUI.syncBarNow()
        }
    }

    /// 屏幕悬浮按钮 long-press (1.25.0): exit every
    /// app. Land on the desktop first (ZC rhythm),
    /// then close each guest through the red dot's
    /// own path (virtual closeWindow, native
    /// terminate + scene-session destruction).
    static func closeAllApps() {
        // Jonny 1.28.7: long-press close-all must NOT
        // goHome first (host minimize zoom) and then
        // curl -- two animations. Close directly,
        // no curl either (all exits, Jonny).
        let windows = guestWindows()
        lcSetGoLog("floating button close all count=\(windows.count) direct no-zoom no-curl")
        for vc in windows.reversed() {
            dotTapped(0, in: vc, suppressCurl: true)
        }
        LCSetGoNewUI.syncBarNow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            LCSetGoQuickDock.pruneEntries()
            LCSetGoNewUI.syncBarNow()
        }
    }

    /// 窗口控制按钮 flipped: off hides every capsule
    /// now, on reveals the frontmost guest.
    static func switchFlipped() {
        // Mirror into the app-group suite so a guest
        // process (classic mode) reads the same switch.
        sharedDefaults()?.set(enabled, forKey: defaultsKey)
        if enabled {
            if let front = frontmostGuest() {
                reveal(front, why: "switchOn")
            }
        } else {
            for state in states.values {
                state.generation += 1
                state.capsule?.isHidden = true
                state.capsule?.alpha = 0
            }
        }
        lcSetGoLog("traffic lights switch=\(enabled)")
    }
}

// MARK: - 非多任务红绿灯 global copy (1.9.0)
//
// Classic guests never load UIAddOns; TweakLoader loads
// Tweaks/global/*.dylib inside every guest (ZC floating
// button route). The panel installs this same dylib
// there; in a guest it runs only the lights, in the host
// the global copy stays inactive (path check in start).
// Self-update overwrites both copies.
enum LCSetGoGlobalCopy {
    static var globalDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appending(path: "Tweaks", directoryHint: .isDirectory)
            .appending(path: "global", directoryHint: .isDirectory)
    }
    static var globalDylib: URL {
        globalDir.appending(path: "LCSetGo.dylib")
    }
    static var addOnDylib: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appending(path: "Tweaks", directoryHint: .isDirectory)
            .appending(path: "UIAddOns", directoryHint: .isDirectory)
            .appending(path: "LCSetGo.dylib")
    }
    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: globalDylib.path)
    }

    /// Copy + sign + replace, same signer route as
    /// self-update. Source is already signed; signing
    /// the copy again is belt and braces, failure to
    /// sign does not block the copy.
    static func install(from source: URL) async throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: source.path) else {
            throw NSError(domain: "LCSetGo", code: -5,
                          userInfo: [NSLocalizedDescriptionKey:
                                        "找不到模块里的 LCSetGo.dylib，请先在模块页导入"])
        }
        try fm.createDirectory(at: globalDir, withIntermediateDirectories: true)
        let staging = globalDir.appending(path: "LCSetGo-new.dylib")
        if fm.fileExists(atPath: staging.path) {
            try fm.removeItem(at: staging)
        }
        try fm.copyItem(at: source, to: staging)
        await sign(staging)
        if fm.fileExists(atPath: globalDylib.path) {
            _ = try fm.replaceItemAt(globalDylib, withItemAt: staging)
        } else {
            try fm.moveItem(at: staging, to: globalDylib)
        }
        if let sourceHash = fileHash(source) {
            UserDefaults.standard.set(sourceHash,
                                      forKey: syncHashKey)
        }
        lcSetGoLog("global copy installed from=\(source.lastPathComponent)")
    }

    /// 1.26.1 global 自愈同步: global 已存在且与
    /// UIAddOns 内容不一致时, 用 UIAddOns 覆盖同步。
    /// 签名会改文件字节, 两副本不能直接 hash 比对
    /// (会每次启动都同步); 改记录上次同步时
    /// UIAddOns 的 hash, UIAddOns 被手动覆盖/更新
    /// 后 hash 变化即触发。global 不存在不新建。
    private static let syncHashKey = "LCSetGoGlobalSyncSourceHash"
    private static var healStarted = false

    private static func fileHash(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url),
              !data.isEmpty else { return nil }
        var hash: UInt64 = 14695981039346656037
        for byte in data {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return "\(data.count)-\(String(hash, radix: 16))"
    }

    static func healIfNeeded() {
        guard !healStarted else { return }
        healStarted = true
        guard isInstalled else {
            lcSetGoLog("global heal skipped, not installed")
            return
        }
        guard let sourceHash = fileHash(addOnDylib) else {
            lcSetGoLog("global heal skipped, no addOn copy")
            return
        }
        let recorded = UserDefaults.standard
            .string(forKey: syncHashKey)
        // 已同步过这份 UIAddOns 且 global 大小一致
        // = 内容一致, 跳过 (大小兜底 global 被换)。
        let fm = FileManager.default
        let addOnSize = (try? fm.attributesOfItem(
            atPath: addOnDylib.path))?[.size] as? Int
        let globalSize = (try? fm.attributesOfItem(
            atPath: globalDylib.path))?[.size] as? Int
        if recorded == sourceHash, addOnSize == globalSize {
            lcSetGoLog("global heal skipped, in sync")
            return
        }
        lcSetGoLog("global heal syncing recorded=\(recorded ?? "nil") source=\(sourceHash)")
        Task {
            do {
                try await install(from: addOnDylib)
                lcSetGoLog("global heal synced")
            } catch {
                lcSetGoLog("global heal failed: \(error.localizedDescription)")
            }
        }
    }

    static func uninstall() throws {
        if isInstalled {
            try FileManager.default.removeItem(at: globalDylib)
        }
        UserDefaults.standard.removeObject(forKey: syncHashKey)
        lcSetGoLog("global copy uninstalled")
    }

    private static func sign(_ url: URL) async {
        guard let utilsClass = NSClassFromString("LCUtils") as? NSObject.Type,
              utilsClass.responds(to: Selector(("signFilesWithURLs:completionHandler:")))
        else {
            lcSetGoLog("global copy sign skipped: no signer")
            return
        }
        let signed: (Bool, String?) = await withCheckedContinuation { continuation in
            let block: @convention(block) (Bool, NSError?) -> Void = { success, error in
                continuation.resume(returning: (success, error?.localizedDescription))
            }
            _ = utilsClass.perform(
                Selector(("signFilesWithURLs:completionHandler:")),
                with: [url] as NSArray, with: block)
        }
        lcSetGoLog("global copy sign ok=\(signed.0) \(signed.1 ?? "")")
    }
}

// MARK: - new快捷栏 + App切换器/后台卡片 (1.28.5 内测)
// Jonny 2026-12-31: 照搬 ZC, 不要自画。快捷栏视图层
// 按 ZC MultitaskDockView.swift (zcontainer 分支 .140)
// MultitaskDockSwiftView / DockAddAppButton /
// DockHomeButton / AppIconView / onPressGesture 原样
// 移植 (改名 LCSetGo 前缀, 宿主耦合换 Set 镜像表);
// 数值: 栏宽75 图标=栏宽*0.75 间距8 padding4
// indicatorSpace6 把手26x96 tapSlop10 玻璃 opacity0.5
// ultraThinMaterial+白边0.18+阴影 dark+LTR 5秒自动收。
// App切换器按 ZC ZCSwitcherGeometry.swift 整表移植
// (卡宽0.78 步距0.80 标题38+lift8 圆角0.135 堆叠折叠
// 2.25 scalePerPage0.018 上滑关阈值/方向判定), 标题
// 图标29+名居中在卡上方, backdrop systemMaterialDark
// +黑0.18, 无 X 无底部主页键。卡片为静态截图 (可见时
// 缓存, 最小化后用缓存; 无缓存时小图标居中, 不放大)。
// 悬浮按钮双击 = 打开 App切换器。

private var lcSetGoUUIDKey: UInt8 = 0
func lcSetGoSetUUID(_ obj: AnyObject, _ uuid: String) {
    objc_setAssociatedObject(obj, &lcSetGoUUIDKey, uuid, .OBJC_ASSOCIATION_RETAIN)
}
func lcSetGoGetUUID(_ obj: AnyObject) -> String? {
    objc_getAssociatedObject(obj, &lcSetGoUUIDKey) as? String
}

enum LCSetGoNewUI {
    static let quickBarKey = "LCSetGoNewQuickBar"
    static let switcherKey = "LCSetGoAppSwitcher"
    static var quickBarEnabled: Bool {
        UserDefaults.standard.bool(forKey: quickBarKey)
    }
    static var switcherEnabled: Bool {
        UserDefaults.standard.bool(forKey: switcherKey)
    }

    private static var barWindow: LCSetGoPassWindow?
    private static var barVC: LCSetGoQuickBarVC?
    private static var switcherWindow: LCSetGoPassWindow?
    private static var switcherVC: LCSetGoSwitcherVC?
    static var switcherOpen: Bool { switcherWindow != nil }

    static func install() {
        lcSetGoLog("newUI install quickBar=\(quickBarEnabled) switcher=\(switcherEnabled)")
        if quickBarEnabled {
            LCSetGoQuickDock.discoverExisting()
            mountBar()
            barVC?.refresh(showExpanded: true)
        }
    }

    static func quickBarFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: quickBarKey)
        lcSetGoLog("newQuickBar switch=\(on) running=\(LCSetGoQuickDock.entries.count)")
        if on {
            LCSetGoQuickDock.switchFlipped()
            LCSetGoQuickDock.discoverExisting()
            mountBar()
            barVC?.refresh(showExpanded: true)
            if LCSetGoQuickDock.entries.isEmpty {
                lcSetGoLog("newQuickBar on but no running app yet, appears on multitask open")
            }
        } else {
            unmountBar()
            LCSetGoQuickDock.switchFlipped()
        }
    }

    static func switcherFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: switcherKey)
        lcSetGoLog("appSwitcher switch=\(on)")
        if !on { dismissSwitcher(goHome: false) }
    }

    static func appAdded() {
        guard quickBarEnabled else { return }
        mountBar()
        barVC?.refresh(showExpanded: true)
    }

    static func appRemoved() {
        guard quickBarEnabled else { return }
        if LCSetGoQuickDock.entries.isEmpty {
            barVC?.refresh(showExpanded: false)
            barWindow?.isHidden = true
            lcSetGoLog("newQuickBar hidden, no running app")
        } else {
            barVC?.refresh(showExpanded: true)
        }
    }

    static func syncBarNow() {
        guard quickBarEnabled, !switcherOpen else { return }
        barVC?.tickRefresh()
    }

    static func tick() {
        guard quickBarEnabled, !switcherOpen else { return }
        LCSetGoQuickDock.pruneEntries()
        if !LCSetGoQuickDock.entries.isEmpty, barWindow == nil {
            LCSetGoQuickDock.discoverExisting()
            mountBar()
            barVC?.refresh(showExpanded: true)
        } else {
            barVC?.tickRefresh()
        }
    }

    /// Cache a still of each visible guest window so
    /// its switcher card keeps a proper preview after
    /// it is minimized (ZC cards are live windows;
    /// Set cards are stills, cached while visible).
    static func captureSnapshots() {
        for entry in LCSetGoQuickDock.entries {
            entry.captureSnapshotIfVisible()
        }
    }

    private static func mainScene() -> UIWindowScene? {
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene,
                  ws.session.role == .windowApplication
            else { continue }
            return ws
        }
        return UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first
    }

    private static func mountBar() {
        if let barWindow {
            if !LCSetGoQuickDock.entries.isEmpty {
                barWindow.isHidden = false
            }
            return
        }
        guard let scene = mainScene() else {
            lcSetGoLog("newQuickBar mount FAIL no scene")
            return
        }
        let vc = LCSetGoQuickBarVC()
        let win = LCSetGoPassWindow(windowScene: scene)
        win.setValue(2000, forKey: "windowLevel")
        win.backgroundColor = .clear
        win.rootViewController = vc
        win.isHidden = LCSetGoQuickDock.entries.isEmpty
        barVC = vc
        barWindow = win
        lcSetGoLog("newQuickBar mounted entries=\(LCSetGoQuickDock.entries.count) hidden=\(win.isHidden)")
    }

    private static func unmountBar() {
        barWindow?.isHidden = true
        barWindow = nil
        barVC = nil
        lcSetGoLog("newQuickBar unmounted")
    }

    @discardableResult
    static func presentSwitcher(source: String) -> Bool {
        guard switcherEnabled else {
            lcSetGoLog("appSwitcher present skipped switch off source=\(source)")
            return false
        }
        guard !switcherOpen else { return true }
        LCSetGoQuickDock.discoverExisting()
        LCSetGoQuickDock.pruneEntries()
        // Order A B C D (D newest): hosting z-order
        // back->front is recency (host brings the
        // opened/touched window to front); lastUsed
        // only updates on quick-bar taps, so desktop
        // reopen left D in the middle (1.28.16).
        let hosting = LCSetGoQuickDock.hostingView()
        let zIndex = { (e: LCSetGoQuickDock.Entry) -> Int in
            guard let hosting, let v = e.view,
                  let i = hosting.subviews.firstIndex(of: v)
            else { return -1 }
            return i
        }
        let entries = LCSetGoQuickDock.entries
            .filter { $0.view != nil }
            .sorted {
                let a = zIndex($0), b = zIndex($1)
                if a != b { return a < b }
                return $0.lastUsed < $1.lastUsed
            }
        guard !entries.isEmpty else {
            lcSetGoLog("appSwitcher present FAIL no running app source=\(source)")
            return false
        }
        guard let scene = mainScene() else { return false }
        let vc = LCSetGoSwitcherVC(entries: entries)
        vc.onDismiss = { goHome in
            dismissSwitcher(goHome: goHome)
        }
        let win = LCSetGoPassWindow(windowScene: scene)
        win.setValue(2002, forKey: "windowLevel")
        win.backgroundColor = .clear
        win.rootViewController = vc
        win.isHidden = false
        switcherVC = vc
        switcherWindow = win
        barVC?.setHiddenForSwitcher(true)
        barWindow?.isHidden = true
        LCSetGoFloatingButton.setHiddenForSwitcher(true)
        lcSetGoLog("appSwitcher presented source=\(source) cards=\(entries.count) zcGeometry=true")
        return true
    }

    static func dismissSwitcher(goHome: Bool) {
        guard switcherWindow != nil else { return }
        switcherVC?.restoreBorrowed()
        switcherWindow?.isHidden = true
        switcherWindow = nil
        switcherVC = nil
        barVC?.setHiddenForSwitcher(false)
        LCSetGoFloatingButton.setHiddenForSwitcher(false)
        if quickBarEnabled, !LCSetGoQuickDock.entries.isEmpty {
            mountBar()
            barWindow?.isHidden = false
            barVC?.refresh(showExpanded: true)
        }
        lcSetGoLog("appSwitcher dismissed goHome=\(goHome)")
        if goHome { LCSetGoTrafficLights.goHome() }
    }
}

/// Pass-through window: only the bar / cards take touches.
final class LCSetGoPassWindow: UIWindow {
    override func hitTest(
        _ point: CGPoint, with event: UIEvent?
    ) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if hit == self || hit == rootViewController?.view {
            return (rootViewController as? LCSetGoSwitcherVC) != nil
                ? hit : nil
        }
        return hit
    }
    override var canBecomeKey: Bool { false }
}

// MARK: - ZC MultitaskDockManager (Set 适配层)
// Constants / layout math verbatim from ZC; data and
// actions come from Set's mirrored entries instead of
// the host manager.

@available(iOS 16.0, *)
final class LCSetGoDockModel: ObservableObject {
    struct Item: Identifiable, Equatable {
        let id: String
        let name: String
        let icon: UIImage?
        let isHidden: Bool
        static func == (a: Item, b: Item) -> Bool {
            a.id == b.id && a.name == b.name
                && a.isHidden == b.isHidden
                && a.icon === b.icon
        }
    }

    enum DockAnchor { case top, middle, bottom }

    struct Constants {
        static let defaultDockWidth: CGFloat = 75.0
        static let minAdaptiveDockWidth: CGFloat = 50.0
        static let minAdaptiveIconSize: CGFloat = 10.0
        static let tuckedTabWidth: CGFloat = 26.0
        static let tuckedTabHeight: CGFloat = 96.0
        static let indicatorSpace: CGFloat = 6.0
        static let tapSlop: CGFloat = 10.0
        static let tuckDragDistance: CGFloat = 30.0
        static let tuckThrowDistance: CGFloat = 120.0
        static let adaptiveWidthVerticalMargin: CGFloat = 20.0
        static let dockVerticalMargin: CGFloat = 30.0
        static let dockContentSpacing: CGFloat = 8.0
        static let panelBasePadding: CGFloat = 4.0
        static let panelPaddingPerExtraWidth: CGFloat = 0.2
        static let iconToWidthRatio: CGFloat = 0.75
        static let maxHeightRatioOfAvailableArea: CGFloat = 0.85
        static let standardAnimationDuration: TimeInterval = 0.3
        static let longAnimationDuration: TimeInterval = 0.4
        static let standardSpringDamping: CGFloat = 0.8
    }

    @Published var apps: [Item] = []
    @Published var isDockHidden = false
    @Published var isDockHiddenForSwitcher = false
    // ZC original logic: dockAnchor = .middle on
    // the singleton manager, in memory only, never
    // persisted. Drag snap updates it for the rest
    // of the process; a fresh launch starts middle.
    // Set's model is recreated per mount, so the
    // anchor/side live in statics (process lifetime,
    // like ZC's singleton) -- NOT UserDefaults.
    // Persisting it (1.28.8-1.28.10) remembered a
    // polluted .bottom forever: first open was
    // always right-bottom no matter the key bump.
    private static var sessionAnchor: DockAnchor = .middle
    private static var sessionOnRight = true
    @Published private(set) var dockAnchor: DockAnchor =
        LCSetGoDockModel.sessionAnchor
    @Published var settingsChanged = false
    // View state lives on the model: the local
    // toolchain has no SwiftUIMacros plugin, so
    // @State/@EnvironmentObject cannot compile here.
    @Published var dragOffset = CGSize.zero
    @Published var pressedIDs = Set<String>()
    @Published var holdingIDs = Set<String>()
    var settleWork: DispatchWorkItem?
    var pendingFrameOffset: CGSize?
    var pendingHomeTap: DispatchWorkItem?

    /// Hosting frame + screen, kept by the VC so the
    /// SwiftUI view's edge math matches ZC's.
    var hostingFrame: CGRect = .zero
    var screenBounds: CGRect = .zero
    var safeAreaInsets: UIEdgeInsets = .zero
    var isOnRightSide = LCSetGoDockModel.sessionOnRight

    private func persistPosition() {
        // ZC: memory only (see sessionAnchor above).
        Self.sessionAnchor = dockAnchor
        Self.sessionOnRight = isOnRightSide
        lcSetGoLog("newQuickBar position anchor=\(dockAnchor) right=\(isOnRightSide) sessionOnly=true")
    }

    var onBringToFront: ((String) -> Void)?
    var onCloseApp: ((String) -> Void)?
    var onPlusTap: (() -> Void)?
    var onPlusLongPress: (() -> Void)?
    var onHomeTap: (() -> Void)?
    var onHomeDoubleTap: (() -> Void)?
    var onHomeLongPress: (() -> Void)?
    var onShowFromHidden: (() -> Void)?
    var onHideToSide: (() -> Void)?
    var onSnap: ((CGPoint) -> Void)?
    var onInteraction: (() -> Void)?

    private var originalDockWidth: CGFloat {
        Constants.defaultDockWidth
    }

    var dockWidth: CGFloat {
        guard !apps.isEmpty else { return originalDockWidth }
        let availableHeight = max(
            screenBounds.height - safeAreaInsets.top
                - safeAreaInsets.bottom, 1)
        let maxSafeHeight = availableHeight
            * Constants.maxHeightRatioOfAvailableArea
        let userWidth = originalDockWidth
        let iconSize = calculateIconSize(for: userWidth)
        let requiredHeight = expandedDockHeight(
            for: userWidth, iconSize: iconSize)
        if requiredHeight > maxSafeHeight {
            let baseHeight = expandedDockBaseHeight(for: userWidth)
            let availableForIcons = maxSafeHeight - baseHeight
            let maxAllowedIconSize = availableForIcons
                / CGFloat(max(dockItemCount, 1))
            let targetIconSize = max(
                Constants.minAdaptiveIconSize, maxAllowedIconSize)
            let targetWidth = targetIconSize
                / Constants.iconToWidthRatio
            return max(Constants.minAdaptiveDockWidth,
                       min(userWidth, targetWidth))
        }
        return userWidth
    }

    var dockHiddenOffset: CGFloat {
        let width = dockWidth
        let panelWidth = calculateIconSize(for: width)
            + panelPadding(for: width) * 2
        let panelInset = max(0, (width - panelWidth) / 2)
        return max(0, width - panelInset
            - Constants.tuckedTabWidth)
    }

    func panelPadding(for width: CGFloat) -> CGFloat {
        max(Constants.panelBasePadding,
            Constants.panelBasePadding
                + (width - Constants.defaultDockWidth)
                * Constants.panelPaddingPerExtraWidth)
    }

    private var dockItemCount: Int { apps.count + 2 }

    private func expandedDockBaseHeight(for width: CGFloat) -> CGFloat {
        let totalSpacingHeight = CGFloat(max(dockItemCount - 1, 0))
            * Constants.dockContentSpacing
        return panelPadding(for: width) * 2
            + totalSpacingHeight
    }

    func expandedDockHeight(for width: CGFloat, iconSize: CGFloat) -> CGFloat {
        expandedDockBaseHeight(for: width)
            + CGFloat(dockItemCount) * iconSize
    }

    var adaptiveIconSize: CGFloat {
        calculateIconSize(for: dockWidth)
    }

    func calculateIconSize(for width: CGFloat) -> CGFloat {
        width * Constants.iconToWidthRatio
    }

    func targetDockHeight() -> CGFloat {
        if isDockHidden { return Constants.tuckedTabHeight }
        return expandedDockHeight(
            for: dockWidth, iconSize: adaptiveIconSize)
    }

    func calculateTargetX(isDockHidden: Bool,
                          isOnRightSide: Bool) -> CGFloat {
        let width = dockWidth
        if isOnRightSide {
            var ans = screenBounds.width - width
            if isDockHidden { ans += dockHiddenOffset }
            return ans
        }
        var ans: CGFloat = 0
        if isDockHidden { ans -= dockHiddenOffset }
        return ans
    }

    func targetY(for anchor: DockAnchor,
                 dockHeight: CGFloat) -> CGFloat {
        let minY = safeAreaInsets.top
            + Constants.dockVerticalMargin
        let maxY = max(minY, screenBounds.height
            - safeAreaInsets.bottom - dockHeight
            - Constants.dockVerticalMargin)
        switch anchor {
        case .top: return minY
        case .middle:
            // Force true center regardless of safe
            // area / margins: y=(bounds.height-h)/2.
            // Log 2026-12-31: firstLayout was already
            // middle (y=382 h=192 bounds=932); the
            // bar ended right-bottom because a later
            // spurious snap rewrote anchor=.bottom.
            return max(0, (screenBounds.height
                - dockHeight) / 2)
        case .bottom: return maxY
        }
    }

    func snapOrigin(forProjected projected: CGRect) -> CGPoint {
        // Never let a bogus projection (no layout yet)
        // throw the bar to an anchor it was not
        // dragged to.
        guard screenBounds.height > 0,
              !hostingFrame.isEmpty else {
            return hostingFrame.origin
        }
        let top = safeAreaInsets.top
        let third = (screenBounds.height
            - safeAreaInsets.bottom - top) / 3
        if projected.midY < top + third {
            dockAnchor = .top
        } else if projected.midY > top + third * 2 {
            dockAnchor = .bottom
        } else {
            dockAnchor = .middle
        }
        isOnRightSide = projected.midX > screenBounds.width / 2
        persistPosition()
        let x = calculateTargetX(isDockHidden: false,
                                 isOnRightSide: isOnRightSide)
        return CGPoint(x: x, y: targetY(
            for: dockAnchor, dockHeight: targetDockHeight()))
    }

    func dragTucksDock(from frame: CGRect,
                       translation: CGSize,
                       predicted: CGSize) -> Bool {
        let right = frame.midX > screenBounds.width / 2
        let isSideways = abs(translation.width)
                > abs(translation.height) * 1.2
            || abs(predicted.width)
                > abs(predicted.height) * 1.2
        let toward = right ? translation.width : -translation.width
        let predictedToward = right
            ? predicted.width : -predicted.width
        return isSideways
            && (toward > Constants.tuckDragDistance
                || predictedToward > Constants.tuckThrowDistance)
    }

    func pullBringsDockOut(from frame: CGRect,
                           translation: CGSize) -> Bool {
        let inward = frame.midX > screenBounds.width / 2
            ? -translation.width : translation.width
        return inward > 15
    }

    func noteDockInteraction() { onInteraction?() }
    func showDockFromHidden() { onShowFromHidden?() }
    func hideDockToSide() { onHideToSide?() }
    func updateFrameAfterAnimation(finalOffset: CGSize) {
        onSnap?(CGPoint(
            x: hostingFrame.origin.x + finalOffset.width,
            y: hostingFrame.origin.y + finalOffset.height))
    }
    var isTaskSwitcherOpen: Bool { LCSetGoNewUI.switcherOpen }
    func goHome() { onHomeTap?() }
    func closeAllApps() { onHomeLongPress?() }
    @discardableResult
    func openTaskSwitcher() -> Bool {
        if let onHomeDoubleTap {
            onHomeDoubleTap()
            return true
        }
        return false
    }
}

// MARK: - ZC MultitaskDockSwiftView (verbatim port)

@available(iOS 16.0, *)
struct LCSetGoDockSwiftView: View {
    @ObservedObject var dockManager: LCSetGoDockModel
    private var dragOffset: CGSize {
        get { dockManager.dragOffset }
        nonmutating set { dockManager.dragOffset = newValue }
    }
    private var settleWork: DispatchWorkItem? {
        get { dockManager.settleWork }
        nonmutating set { dockManager.settleWork = newValue }
    }
    private var pendingFrameOffset: CGSize? {
        get { dockManager.pendingFrameOffset }
        nonmutating set { dockManager.pendingFrameOffset = newValue }
    }

    private var dynamicPadding: CGFloat {
        dockManager.panelPadding(for: dockManager.dockWidth)
    }
    private var panelCornerRadius: CGFloat {
        dockManager.adaptiveIconSize / 2 + dynamicPadding
    }
    private var panelWidth: CGFloat {
        dockManager.adaptiveIconSize + dynamicPadding * 2
    }
    private var panelAlignment: Alignment {
        switch dockManager.dockAnchor {
        case .top: return .top
        case .middle: return .center
        case .bottom: return .bottom
        }
    }
    private var isOnRightEdge: Bool {
        let frame = dockManager.hostingFrame
        guard !frame.isEmpty,
              dockManager.screenBounds.width > 0 else {
            return true
        }
        return frame.midX > dockManager.screenBounds.width / 2
    }
    private var tuckedVisibleWidth: CGFloat {
        let frame = dockManager.hostingFrame
        let screen = dockManager.screenBounds
        guard screen.width > 0 else { return 0 }
        let visibleFrameWidth = isOnRightEdge
            ? screen.maxX - frame.minX
            : frame.maxX - screen.minX
        let panelInset = (frame.width - panelWidth) / 2
        return min(max(visibleFrameWidth - panelInset, 0),
                   panelWidth)
    }

    private var panel: some View {
        VStack(spacing: LCSetGoDockModel.Constants.dockContentSpacing) {
            ForEach(dockManager.apps) { app in
                LCSetGoDockAppIconView(app: app, dockManager: dockManager)
                    .transition(.opacity)
            }
            LCSetGoDockAddAppButton(dockManager: dockManager)
            LCSetGoDockHomeButton(dockManager: dockManager)
        }
        .padding(dynamicPadding)
        .contentShape(.rect(cornerRadius: panelCornerRadius))
    }

    private var tuckedTab: some View {
        Image(systemName: isOnRightEdge
              ? "chevron.compact.left"
              : "chevron.compact.right")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(.white.opacity(0.9))
            .frame(width: tuckedVisibleWidth)
            .frame(width: panelWidth,
                   height: LCSetGoDockModel.Constants.tuckedTabHeight,
                   alignment: isOnRightEdge ? .leading : .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("显示快捷栏"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                dockManager.showDockFromHidden()
            }
    }

    var body: some View {
        if dockManager.isDockHiddenForSwitcher {
            Color.clear
        } else {
            dockBody
        }
    }

    private var dockBody: some View {
        GeometryReader { g in
            Group {
                if dockManager.isDockHidden {
                    tuckedTab
                } else {
                    panel
                }
            }
            .background {
                Group {
                    if #available(iOS 26.0, *) {
                        RoundedRectangle(cornerRadius: panelCornerRadius)
                            .fill(.clear)
                            .glassEffect(.regular,
                                         in: .rect(cornerRadius: panelCornerRadius))
                    } else if #available(iOS 17.0, *) {
                        RoundedRectangle(cornerRadius: panelCornerRadius)
                            .fill(.ultraThinMaterial)
                            .strokeBorder(.white.opacity(0.18),
                                          lineWidth: 0.5)
                            .shadow(color: .black.opacity(0.25),
                                    radius: 18, y: 8)
                    } else {
                        RoundedRectangle(cornerRadius: panelCornerRadius)
                            .fill(Color.white.opacity(0.18))
                            .overlay(
                                RoundedRectangle(
                                    cornerRadius: panelCornerRadius)
                                    .strokeBorder(
                                        .white.opacity(0.18),
                                        lineWidth: 0.5))
                            .shadow(color: .black.opacity(0.25),
                                    radius: 18, y: 8)
                    }
                }
                .opacity(0.5)
            }
            .environment(\.colorScheme, .dark)
            .environment(\.layoutDirection, .leftToRight)
            .offset(dragOffset)
            .frame(width: g.size.width, height: g.size.height,
                   alignment: panelAlignment)
        }
        .overlay {
            if dockManager.isDockHidden {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture {
                        dockManager.showDockFromHidden()
                    }
                    .accessibilityHidden(true)
            }
        }
        .ignoresSafeArea()
        .simultaneousGesture(
            DragGesture(minimumDistance: 8,
                        coordinateSpace: .global)
            .onChanged { value in
                if let work = self.settleWork {
                    work.cancel()
                    self.settleWork = nil
                    if let pending = self.pendingFrameOffset {
                        // Clear pending BEFORE the
                        // final layout: layoutBar
                        // refuses to move the frame
                        // while a settle is pending
                        // (mid-settle tick = fly to
                        // top, see layoutBar).
                        self.pendingFrameOffset = nil
                        dockManager.updateFrameAfterAnimation(
                            finalOffset: pending)
                    }
                }
                self.dragOffset = value.translation
            }
            .onEnded { value in
                dockManager.noteDockInteraction()
                let frame = dockManager.hostingFrame
                let settle = Animation.spring(
                    response: LCSetGoDockModel.Constants.longAnimationDuration,
                    dampingFraction: LCSetGoDockModel.Constants.standardSpringDamping)
                let duration = LCSetGoDockModel.Constants.longAnimationDuration
                if dockManager.isDockHidden {
                    if dockManager.pullBringsDockOut(
                        from: frame, translation: value.translation) {
                        dockManager.showDockFromHidden()
                        UIImpactFeedbackGenerator(style: .light)
                            .impactOccurred()
                    }
                    withAnimation(settle) {
                        self.dragOffset = .zero
                    }
                    let work = DispatchWorkItem {
                        self.settleWork = nil
                    }
                    self.settleWork = work
                    DispatchQueue.main.asyncAfter(
                        deadline: .now() + duration, execute: work)
                    return
                }
                if dockManager.dragTucksDock(
                    from: frame, translation: value.translation,
                    predicted: value.predictedEndTranslation) {
                    dockManager.hideDockToSide()
                    UIImpactFeedbackGenerator(style: .medium)
                        .impactOccurred()
                    withAnimation(settle) {
                        self.dragOffset = .zero
                    }
                    let work = DispatchWorkItem {
                        self.settleWork = nil
                    }
                    self.settleWork = work
                    DispatchQueue.main.asyncAfter(
                        deadline: .now() + duration, execute: work)
                    return
                }
                // Long-press home/app already fired
                // (closeAll/close): this drag-end is
                // the same touch lifting, NOT a bar
                // drag. Log proof: every home
                // long-press closeAll was followed by
                // "position anchor=bottom" -- the bar
                // hid/shrank under the finger, local
                // translation ran away past the bottom
                // third, and .bottom stuck in session
                // memory, so next open was right-bottom.
                // Never snap from a long-press touch,
                // an empty bar, or a hidden bar.
                if !dockManager.holdingIDs.isEmpty
                    || dockManager.apps.isEmpty
                    || dockManager.isDockHidden {
                    lcSetGoLog("newQuickBar snap skipped holding=\(dockManager.holdingIDs) apps=\(dockManager.apps.count) hidden=\(dockManager.isDockHidden) translation=\(value.translation)")
                    withAnimation(settle) {
                        self.dragOffset = .zero
                    }
                    return
                }
                // Anchor from where the finger actually
                // left the bar, not the predicted flick
                // end: prediction threw it to bottom and
                // persisted that as the remembered spot.
                if hypot(value.translation.width,
                         value.translation.height) < 20 {
                    withAnimation(settle) {
                        self.dragOffset = .zero
                    }
                    return
                }
                let projected = frame.offsetBy(
                    dx: value.translation.width,
                    dy: value.translation.height)
                let origin = dockManager.snapOrigin(
                    forProjected: projected)
                let newOffset = CGSize(
                    width: origin.x - frame.origin.x,
                    height: origin.y - frame.origin.y)
                withAnimation(settle) {
                    self.dragOffset = newOffset
                }
                UISelectionFeedbackGenerator().selectionChanged()
                self.pendingFrameOffset = newOffset
                let work = DispatchWorkItem {
                    // One synchronous block, no render
                    // in between: clear pending (else
                    // layoutBar's mid-settle guard
                    // blocks the final layout), zero
                    // the offset, then final frame.
                    self.pendingFrameOffset = nil
                    self.settleWork = nil
                    self.dragOffset = .zero
                    dockManager.updateFrameAfterAnimation(
                        finalOffset: newOffset)
                }
                self.settleWork = work
                DispatchQueue.main.asyncAfter(
                    deadline: .now() + duration, execute: work)
            }
        )
        .animation(.spring(
            response: LCSetGoDockModel.Constants.standardAnimationDuration,
            dampingFraction: LCSetGoDockModel.Constants.standardSpringDamping),
            value: dockManager.isDockHidden)
        .onAppear {
            dockManager.noteDockInteraction()
        }
    }
}

// MARK: - ZC DockAddAppButton (verbatim port, +号占位)

@available(iOS 16.0, *)
struct LCSetGoDockAddAppButton: View {
    @ObservedObject var dockManager: LCSetGoDockModel
    private var pressID: String { "LCSetGoDockAddAppButton" }
    private var isPressed: Bool {
        get { dockManager.pressedIDs.contains(pressID) }
        nonmutating set {
            if newValue { dockManager.pressedIDs.insert(pressID) }
            else { dockManager.pressedIDs.remove(pressID) }
        }
    }
    private var isHoldingAfterLongPress: Bool {
        get { dockManager.holdingIDs.contains(pressID) }
        nonmutating set {
            if newValue { dockManager.holdingIDs.insert(pressID) }
            else { dockManager.holdingIDs.remove(pressID) }
        }
    }

    var body: some View {
        let iconSize = dockManager.adaptiveIconSize
        Image(systemName: "plus")
            .font(.system(size: iconSize * 0.4, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: iconSize, height: iconSize)
            .background(Circle().fill(
                Color.white.opacity(isPressed ? 0.24 : 0.14)))
            .scaleEffect(isPressed ? 0.92 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
            .contentShape(.circle)
            .lcSetGoOnPressGesture(
                onPress: { isPressed = true },
                onCancel: {
                    isPressed = false
                    isHoldingAfterLongPress = false
                },
                onRelease: { _ in release() })
            .simultaneousGesture(longPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("添加应用")
            .accessibilityAddTraits(.isButton)
    }

    private var longPress: some Gesture {
        LongPressGesture(minimumDuration: 0.5, maximumDistance: 5)
            .onEnded { _ in
                isPressed = false
                isHoldingAfterLongPress = true
                dockManager.noteDockInteraction()
                UIImpactFeedbackGenerator(style: .medium)
                    .impactOccurred()
                dockManager.onPlusLongPress?()
            }
    }

    private func release() {
        isPressed = false
        dockManager.noteDockInteraction()
        if isHoldingAfterLongPress {
            isHoldingAfterLongPress = false
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dockManager.onPlusTap?()
    }
}

// MARK: - ZC DockHomeButton (verbatim port)

@available(iOS 16.0, *)
struct LCSetGoDockHomeButton: View {
    @ObservedObject var dockManager: LCSetGoDockModel
    private var pressID: String { "LCSetGoDockHomeButton" }
    private var isPressed: Bool {
        get { dockManager.pressedIDs.contains(pressID) }
        nonmutating set {
            if newValue { dockManager.pressedIDs.insert(pressID) }
            else { dockManager.pressedIDs.remove(pressID) }
        }
    }
    private var isHoldingAfterLongPress: Bool {
        get { dockManager.holdingIDs.contains(pressID) }
        nonmutating set {
            if newValue { dockManager.holdingIDs.insert(pressID) }
            else { dockManager.holdingIDs.remove(pressID) }
        }
    }
    private var pendingTapWorkItem: DispatchWorkItem? {
        get { dockManager.pendingHomeTap }
        nonmutating set { dockManager.pendingHomeTap = newValue }
    }
    private let doubleTapWindow: TimeInterval = 0.3

    private var iconSize: CGFloat {
        dockManager.adaptiveIconSize
    }

    private var icon: some View {
        Image(systemName: "house.fill")
            .font(.system(size: iconSize * 0.38, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: iconSize, height: iconSize)
            .background(Circle().fill(
                Color.white.opacity(isPressed ? 0.24 : 0.14)))
            .scaleEffect(isPressed ? 0.92 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
            .contentShape(.circle)
    }

    var body: some View {
        icon
            .lcSetGoOnPressGesture(
                onPress: { isPressed = true },
                onCancel: {
                    isPressed = false
                    isHoldingAfterLongPress = false
                },
                onRelease: { _ in release() })
            .simultaneousGesture(longPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("主页")
            .accessibilityAddTraits(.isButton)
            .onDisappear {
                pendingTapWorkItem?.cancel()
                pendingTapWorkItem = nil
            }
    }

    private var longPress: some Gesture {
        LongPressGesture(minimumDuration: 0.5, maximumDistance: 5)
            .onEnded { _ in
                isPressed = false
                isHoldingAfterLongPress = true
                pendingTapWorkItem?.cancel()
                pendingTapWorkItem = nil
                dockManager.noteDockInteraction()
                UIImpactFeedbackGenerator(style: .medium)
                    .impactOccurred()
                dockManager.closeAllApps()
            }
    }

    private func release() {
        isPressed = false
        dockManager.noteDockInteraction()
        if isHoldingAfterLongPress {
            isHoldingAfterLongPress = false
            return
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if dockManager.isTaskSwitcherOpen {
            pendingTapWorkItem?.cancel()
            pendingTapWorkItem = nil
            dockManager.goHome()
        } else if pendingTapWorkItem != nil {
            pendingTapWorkItem?.cancel()
            pendingTapWorkItem = nil
            if !dockManager.openTaskSwitcher() {
                dockManager.goHome()
            }
        } else {
            let workItem = DispatchWorkItem { [self] in
                pendingTapWorkItem = nil
                dockManager.goHome()
            }
            pendingTapWorkItem = workItem
            DispatchQueue.main.asyncAfter(
                deadline: .now() + doubleTapWindow,
                execute: workItem)
        }
    }
}

// MARK: - ZC AppIconView (verbatim port)

@available(iOS 16.0, *)
struct LCSetGoDockAppIconView: View {
    let app: LCSetGoDockModel.Item
    @ObservedObject var dockManager: LCSetGoDockModel
    private var isPressed: Bool {
        get { dockManager.pressedIDs.contains(app.id) }
        nonmutating set {
            if newValue { dockManager.pressedIDs.insert(app.id) }
            else { dockManager.pressedIDs.remove(app.id) }
        }
    }
    private var isHoldingAfterLongPress: Bool {
        get { dockManager.holdingIDs.contains(app.id) }
        nonmutating set {
            if newValue { dockManager.holdingIDs.insert(app.id) }
            else { dockManager.holdingIDs.remove(app.id) }
        }
    }

    private var iconSize: CGFloat {
        dockManager.adaptiveIconSize
    }

    var body: some View {
        Group {
            if let icon = app.icon {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
                    .frame(width: iconSize * 1.24,
                           height: iconSize * 1.24)
            } else {
                Color.white.opacity(0.12)
                    .overlay {
                        Text(String(app.name.prefix(1)))
                            .font(.system(size: iconSize * 0.4,
                                          weight: .semibold))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: iconSize, height: iconSize)
        .clipShape(.circle)
        .opacity(app.isHidden ? 0.5 : 1)
        .overlay(alignment: .bottom) {
            Circle()
                .fill(.white.opacity(0.9))
                .frame(width: 4, height: 4)
                .offset(y: 7)
                .opacity(app.isHidden ? 0 : 1)
                .accessibilityHidden(true)
        }
        .animation(.easeInOut(duration: 0.2), value: app.isHidden)
        .brightness(isPressed ? -0.08 : 0)
        .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
        .scaleEffect(isPressed ? 0.92 : 1.0)
        .animation(.easeInOut(duration: 0.1), value: isPressed)
        .lcSetGoOnPressGesture(
            onPress: { isPressed = true },
            onCancel: {
                isPressed = false
                isHoldingAfterLongPress = false
            },
            onRelease: { _ in release() })
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5,
                             maximumDistance: 5)
                .onEnded { _ in closeFromLongPress() })
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(.isButton)
    }

    private func release() {
        isPressed = false
        dockManager.noteDockInteraction()
        if isHoldingAfterLongPress {
            isHoldingAfterLongPress = false
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dockManager.onBringToFront?(app.id)
    }

    private func closeFromLongPress() {
        isPressed = false
        isHoldingAfterLongPress = true
        dockManager.noteDockInteraction()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dockManager.onCloseApp?(app.id)
    }
}

// MARK: - ZC onPressGesture (verbatim port)

@available(iOS 16.0, *)
extension View {
    func lcSetGoOnPressGesture(
        onPress: @escaping () -> Void,
        onCancel: @escaping () -> Void,
        onRelease: @escaping (_ location: CGPoint) -> Void
    ) -> some View {
        self.simultaneousGesture(
            DragGesture(minimumDistance: 0,
                        coordinateSpace: .global)
                .onChanged { value in
                    if value.translation == CGSize.zero {
                        onPress()
                    } else if hypot(value.translation.width,
                                    value.translation.height)
                        > LCSetGoDockModel.Constants.tapSlop {
                        onCancel()
                    }
                }
                .onEnded { value in
                    if hypot(value.translation.width,
                             value.translation.height)
                        > LCSetGoDockModel.Constants.tapSlop {
                        onCancel()
                    } else {
                        onRelease(value.startLocation)
                    }
                }
        )
    }
}

// MARK: - 快捷栏承载 VC (宿主耦合层)

final class LCSetGoQuickBarVC: UIViewController {
    private let model = LCSetGoDockModel()
    private var hosting: UIHostingController<AnyView>?
    private var autoHideWork: DispatchWorkItem?
    private var signature = ""
    private var loggedFirstLayout = false
    private var lastLoggedFrame = CGRect.zero

    override func loadView() {
        let v = UIView()
        v.backgroundColor = .clear
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        model.onBringToFront = { [weak self] uuid in
            LCSetGoQuickDock.bringToFront(uuid: uuid)
            self?.signature = ""
            self?.refresh(showExpanded: false)
            self?.noteInteraction()
        }
        model.onCloseApp = { uuid in
            lcSetGoLog("newQuickBar long-press close uuid=\(uuid)")
            LCSetGoQuickDock.close(uuid: uuid)
        }
        model.onPlusTap = {
            lcSetGoLog("newQuickBar plus tap placeholder (后期加选app/分屏)")
        }
        model.onPlusLongPress = {
            lcSetGoLog("newQuickBar plus long-press placeholder (后期分屏)")
        }
        model.onHomeTap = { [weak self] in
            lcSetGoLog("newQuickBar home single-tap goHome")
            LCSetGoTrafficLights.goHome()
            self?.noteInteraction()
        }
        model.onHomeDoubleTap = {
            lcSetGoLog("newQuickBar home double-tap")
            if !LCSetGoNewUI.presentSwitcher(source: "quickBarHome") {
                LCSetGoTrafficLights.goHome()
            }
        }
        model.onHomeLongPress = {
            lcSetGoLog("newQuickBar home long-press closeAll")
            LCSetGoTrafficLights.closeAllApps()
        }
        model.onShowFromHidden = { [weak self] in
            self?.setDockHidden(false)
            lcSetGoLog("newQuickBar handle tap/pull expand")
        }
        model.onHideToSide = { [weak self] in
            self?.setDockHidden(true)
            lcSetGoLog("newQuickBar drag tuck collapse")
        }
        model.onSnap = { [weak self] _ in
            self?.layoutBar(animated: false)
            self?.noteInteraction()
        }
        model.onInteraction = { [weak self] in
            self?.noteInteraction()
        }
        let host = UIHostingController(rootView: AnyView(
            LCSetGoDockSwiftView(dockManager: model)))
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        hosting = host
        refresh(showExpanded: true)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutBar(animated: false)
    }

    func setHiddenForSwitcher(_ hidden: Bool) {
        model.isDockHiddenForSwitcher = hidden
        hosting?.view.isHidden = hidden
    }

    private func syncModel() {
        model.screenBounds = view.bounds
        model.safeAreaInsets = view.safeAreaInsets
        // Frontmost visible guest in hosting order;
        // every other running app is background
        // (ZC hiddenAppUUIDs: icon dims, dot drops),
        // including a visible-but-covered window
        // after reopening another app from desktop.
        let hosting = LCSetGoQuickDock.hostingView()
        var frontView: UIView?
        if let hosting {
            for sub in hosting.subviews
            where !sub.isHidden && sub.alpha > 0.1 {
                if LCSetGoQuickDock.entries.contains(
                    where: { $0.view === sub }) {
                    frontView = sub
                }
            }
        }
        let items = LCSetGoQuickDock.entries.map { entry in
            LCSetGoDockModel.Item(
                id: entry.uuid, name: entry.name,
                icon: LCSetGoQuickDock.icon(
                    name: entry.name, uuid: entry.uuid),
                isHidden: entry.view?.isHidden == true
                    || (entry.view?.alpha ?? 0) < 0.1
                    || (frontView != nil
                        && entry.view !== frontView))
        }
        let sig = items.map {
            "\($0.id):\($0.isHidden ? 0 : 1)"
        }.joined(separator: ",")
        if sig != signature {
            signature = sig
            model.apps = items
            lcSetGoLog("newQuickBar rebuild entries=\(items.count)")
        }
    }

    private func layoutBar(animated: Bool) {
        // First mount: root view may not be sized yet;
        // laying out then pinned the bar bottom-right.
        // viewDidLayoutSubviews re-runs once sized.
        guard let hosting, view.bounds.width > 0,
              view.bounds.height > 200 else { return }
        syncModel()
        if model.apps.isEmpty {
            // No stale drag offset may carry into
            // the next open.
            model.dragOffset = .zero
            model.settleWork?.cancel()
            model.settleWork = nil
            model.pendingFrameOffset = nil
        }
        // Snap settle in flight (1.28.13, Jonny:
        // bottom->middle sometimes flies to the
        // top, then lands middle): dockAnchor is
        // already the NEW anchor while dragOffset
        // is still animating from the finger
        // translation to the snap offset against
        // the OLD hosting frame. The 0.7s tick /
        // viewDidLayoutSubviews landing inside
        // the 0.4s settle moved the hosting frame
        // to the new anchor early, so frame +
        // still-negative dragOffset put the bar
        // at the top until settle zeroed the
        // offset. Never move the frame mid-settle;
        // the settle work item clears pending,
        // zeroes the offset and layouts final in
        // one synchronous block.
        if model.pendingFrameOffset != nil
            || model.settleWork != nil {
            return
        }
        let width = model.dockWidth
        let height = model.targetDockHeight()
        let x = model.calculateTargetX(
            isDockHidden: model.isDockHidden,
            isOnRightSide: model.isOnRightSide)
        let y = model.targetY(for: model.dockAnchor,
                              dockHeight: height)
        let frame = CGRect(x: x, y: y,
                           width: width, height: height)
        model.hostingFrame = frame
        if !loggedFirstLayout || frame != lastLoggedFrame {
            let first = !loggedFirstLayout
            loggedFirstLayout = true
            lastLoggedFrame = frame
            lcSetGoLog("newQuickBar \(first ? "firstLayout" : "layout") anchor=\(model.dockAnchor) right=\(model.isOnRightSide) frame=\(frame) bounds=\(view.bounds) safe=\(view.safeAreaInsets) apps=\(model.apps.count) hidden=\(model.isDockHidden)")
        }
        if animated {
            UIView.animate(
                withDuration: LCSetGoDockModel.Constants.standardAnimationDuration,
                delay: 0,
                usingSpringWithDamping: 0.7,
                initialSpringVelocity: 0.5,
                options: [.beginFromCurrentState,
                          .allowUserInteraction]) {
                hosting.view.frame = frame
            }
        } else {
            hosting.view.frame = frame
        }
    }

    private func setDockHidden(_ hidden: Bool) {
        model.isDockHidden = hidden
        layoutBar(animated: true)
        if !hidden { noteInteraction() }
    }

    func refresh(showExpanded: Bool) {
        syncModel()
        if showExpanded, !LCSetGoQuickDock.entries.isEmpty {
            model.isDockHidden = false
            view.window?.isHidden = false
            // Jonny: appear in place, no fly-over
            // animation from the initial frame.
            layoutBar(animated: false)
            noteInteraction()
        } else {
            layoutBar(animated: false)
        }
    }

    func tickRefresh() {
        syncModel()
        if LCSetGoQuickDock.entries.isEmpty {
            view.window?.isHidden = true
        } else {
            layoutBar(animated: false)
        }
    }

    /// ZC noteDockInteraction: 5s 无操作收起小把手。
    private func noteInteraction() {
        autoHideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !model.isDockHidden,
                  !model.apps.isEmpty,
                  !LCSetGoNewUI.switcherOpen else { return }
            setDockHidden(true)
            lcSetGoLog("newQuickBar auto-collapse 5s")
        }
        autoHideWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 5, execute: work)
    }
}

// MARK: - ZC ZCSwitcherGeometry (整表移植)

enum LCSetGoSwitcherMetrics {
    static let cardWidthShare: CGFloat = 0.78
    static let landscapeCardWidthShare: CGFloat = 0.78
    static let cardHeightShare: CGFloat = 0.72
    static let cardAreaBottomRoom: CGFloat = 50
    static let strideShare: CGFloat = 0.80
    static let centerOffsetShare: CGFloat = 0
    static let centerYShare: CGFloat = 0.53
    static let centerYBottomFactor: CGFloat = 1.018
    static let titleBarHeight: CGFloat = 38
    static let titleLift: CGFloat = 8
    static let previewCornerShare: CGFloat = 0.108 // native ~36pt on 335 card; 0.135=45 too round (Jonny)
    static let stackFold: CGFloat = 2.25
    static let scalePerPage: CGFloat = 0.018
    static let titleIconSize: CGFloat = 29
    static let titleIconCornerRadius: CGFloat = 7
    static let flickVelocity: CGFloat = 0.45
    // 1.28.43 (Jonny approved study route):
    // horizontal driving is the native scroll
    // pan again (bounces + .fast deceleration +
    // willEndDragging target snap, ZC route).
    // Deleted: cardPan horizontal drive, drag
    // gain/resistance, tanh rubber-band, edge
    // blend zone, snap spring. Inside bounds
    // strictly 1:1, overscroll is the system
    // rubber-band, release velocity hands off
    // to system deceleration/snap. The custom
    // stack triple-attenuated gain at both
    // ends (slope collapsed to ~0.02 = 顿).
    static let flickPageNudge: CGFloat = 0.05
    static let closeProjectionShare: CGFloat = 0.12
    static let closeVelocityMin: CGFloat = -2200
    static let closeVelocityMax: CGFloat = 1400
    static let closeThresholdShare: CGFloat = 0.23
    static let closeMinRise: CGFloat = 8
    static let closeDirectionRatio: CGFloat = 1.12
    static let dragDirectionRatio: CGFloat = 1.2
    static let pullDownResistance: CGFloat = 0.25
}

struct LCSetGoSwitcherLayout {
    let screenSize: CGSize
    let areaTop: CGFloat
    let areaBottom: CGFloat
    let cardSize: CGSize
    let stride: CGFloat
    let center: CGPoint
    let cornerRadius: CGFloat
    let cardCount: Int

    init(screenSize: CGSize, safeTop: CGFloat,
         safeBottom: CGFloat, cardCount: Int) {
        self.screenSize = screenSize
        self.cardCount = cardCount
        areaTop = safeTop
        areaBottom = screenSize.height - safeBottom - 24
        let areaHeight = max(areaBottom - areaTop, 1)
        let cardHeight = min(
            LCSetGoSwitcherMetrics.cardHeightShare * screenSize.height,
            areaHeight - LCSetGoSwitcherMetrics.cardAreaBottomRoom)
        let isLandscape = screenSize.width > screenSize.height
        let cardWidth = isLandscape
            ? LCSetGoSwitcherMetrics.landscapeCardWidthShare * cardHeight
            : LCSetGoSwitcherMetrics.cardWidthShare * screenSize.width
        cardSize = CGSize(width: cardWidth,
                          height: max(cardHeight, 1))
        cornerRadius = cardWidth
            * LCSetGoSwitcherMetrics.previewCornerShare
        stride = LCSetGoSwitcherMetrics.strideShare * cardWidth
        let centerX = screenSize.width / 2
            + (cardCount > 1
               ? LCSetGoSwitcherMetrics.centerOffsetShare * cardWidth
               : 0)
        let centerY = min(
            areaTop + LCSetGoSwitcherMetrics.centerYShare * areaHeight,
            areaBottom - LCSetGoSwitcherMetrics.centerYBottomFactor
                * (cardHeight / 2 + 17))
        center = CGPoint(x: centerX, y: centerY)
    }

    var contentWidth: CGFloat {
        screenSize.width + stride * CGFloat(max(cardCount - 1, 0))
    }
    func pageFloat(forOffset offset: CGFloat) -> CGFloat {
        stride > 0 ? offset / stride : 0
    }
    func offset(forPage page: Int) -> CGFloat {
        stride * CGFloat(page)
    }
    func cardFrame(index: Int, pageFloat: CGFloat,
                   aspect: CGFloat)
        -> (rect: CGRect, scale: CGFloat, zIndex: Int) {
        let rel = CGFloat(index) - pageFloat
        let deckX: CGFloat
        if rel < 0 {
            deckX = stride * rel
                / (1 - LCSetGoSwitcherMetrics.stackFold * rel)
        } else {
            deckX = stride * rel
        }
        let scale = 1 + LCSetGoSwitcherMetrics.scalePerPage
            * min(max(rel, -3), 1)
        let safeAspect = aspect > 0 ? aspect : 1
        let fitWidth = min(cardSize.width,
                           cardSize.height * safeAspect)
        let fitHeight = min(cardSize.height,
                            cardSize.width / safeAspect)
        let rect = CGRect(x: center.x + deckX - fitWidth / 2,
                          y: center.y - fitHeight / 2,
                          width: fitWidth, height: fitHeight)
        return (rect, scale, index + 2)
    }
    func titleFrame(cardRect: CGRect, scale: CGFloat,
                    rel: CGFloat, nameWidth: CGFloat,
                    dragOffsetY: CGFloat = 0)
        -> (iconFrame: CGRect, nameFrame: CGRect, alpha: CGFloat) {
        let iconSize = LCSetGoSwitcherMetrics.titleIconSize
        let gap: CGFloat = 7
        let shownNameWidth = min(
            nameWidth,
            cardRect.width - iconSize - gap - 8)
        // Native/ZC: icon+name at the card's left,
        // above it; stacked neighbours drift with
        // their card and fade out.
        let stackDrift = rel < 0
            ? rel * 0.20 * cardRect.width : 0
        var iconX = cardRect.minX + 4 + stackDrift
        if rel < 0.5 { iconX = max(iconX, 6) }
        let nameX = iconX + iconSize + gap
        // Native: C centered + D right both show
        // icon+name; stacked-left (rel<0) titles
        // must NOT show (old symmetric alpha lit
        // rel -1/0/+1 all full = titles piled at
        // the top, 1.28.16).
        let alpha: CGFloat = rel < 0
            ? min(max(1 + rel * 2.5, 0), 1)
            : min(max((1.6 - rel) / 0.6, 0), 1)
        let barTop = cardRect.minY + dragOffsetY
            - LCSetGoSwitcherMetrics.titleBarHeight
            - LCSetGoSwitcherMetrics.titleLift
        let iconFrame = CGRect(
            x: iconX,
            y: barTop + (LCSetGoSwitcherMetrics.titleBarHeight
                         - iconSize) / 2,
            width: iconSize, height: iconSize)
        let nameFrame = CGRect(
            x: nameX,
            y: barTop + (LCSetGoSwitcherMetrics.titleBarHeight
                         - 24) / 2,
            width: shownNameWidth, height: 24)
        return (iconFrame, nameFrame, alpha)
    }
    func snapPage(pageFloat: CGFloat, velocity: CGFloat,
                  startPage: Int) -> Int {
        var target = Int(pageFloat.rounded())
        if abs(velocity) > LCSetGoSwitcherMetrics.flickVelocity {
            if velocity > 0 {
                target = Int(floor(
                    pageFloat
                    + LCSetGoSwitcherMetrics.flickPageNudge)) + 1
            } else {
                target = Int(ceil(
                    pageFloat
                    - LCSetGoSwitcherMetrics.flickPageNudge)) - 1
            }
        }
        target = min(max(target, startPage - 1), startPage + 1)
        return min(max(target, 0), max(cardCount - 1, 0))
    }
}

func lcSetGoSwitcherResistedTravel(
    _ travel: CGFloat, previewHeight: CGFloat) -> CGFloat {
    guard travel > 0 else { return travel }
    return LCSetGoSwitcherMetrics.pullDownResistance * travel
        / (1 + travel / max(previewHeight, 1))
}

func lcSetGoSwitcherShouldClose(
    travel: CGPoint, startOffset: CGFloat,
    velocityY: CGFloat, previewHeight: CGFloat) -> Bool {
    guard travel.y < -LCSetGoSwitcherMetrics.closeMinRise,
          abs(travel.y)
            > LCSetGoSwitcherMetrics.closeDirectionRatio
            * abs(travel.x) else { return false }
    let clampedVelocity = min(max(
        velocityY, LCSetGoSwitcherMetrics.closeVelocityMin),
        LCSetGoSwitcherMetrics.closeVelocityMax)
    let projected = travel.y + startOffset
        + LCSetGoSwitcherMetrics.closeProjectionShare
        * clampedVelocity
    return projected
        < -LCSetGoSwitcherMetrics.closeThresholdShare
        * previewHeight
}

func lcSetGoSwitcherIsCardDrag(velocity: CGPoint) -> Bool {
    abs(velocity.y)
        > LCSetGoSwitcherMetrics.dragDirectionRatio
        * abs(velocity.x)
}


/// 1.28.29 switcherBorrowed equivalent (ZC has
/// the flag, LC Decorated does not): while deck
/// open, swallow host frame rewrites
/// updateMaximizedFrameWithSettings: /
/// updateWindowedFrameWithSettings: (Decorated
/// .m: scene-settings diff -> view.frame =
/// maxFrame / animated windowed frame). On a
/// transform-scaled borrowed view, setting frame
/// jumps center/bounds fullscreen for a frame =
/// background-return flash. Restore path puts
/// geometry back; host re-runs these on next
/// settings diff after close.
enum LCSetGoSwitcherBorrowGuard {
    private static var installed = false
    private static var originals: [String: IMP] = [:]
    private static var suppressed = 0
    static func install() {
        guard !installed,
              let cls = NSClassFromString(
                "DecoratedAppSceneViewController")
        else { return }
        for name in ["updateMaximizedFrameWithSettings:",
                     "updateWindowedFrameWithSettings:"] {
            let sel = Selector((name))
            guard let method = class_getInstanceMethod(
                cls, sel) else { continue }
            originals[name] = method_getImplementation(method)
            let block: @convention(block) (
                AnyObject, AnyObject?) -> Void = {
                obj, settings in
                if LCSetGoNewUI.switcherOpen {
                    LCSetGoSwitcherBorrowGuard.suppressed += 1
                    if LCSetGoSwitcherBorrowGuard.suppressed <= 3 {
                        lcSetGoLog("appSwitcher borrow guard suppressed \(name) #\(LCSetGoSwitcherBorrowGuard.suppressed)")
                    }
                    return
                }
                guard let imp = LCSetGoSwitcherBorrowGuard
                    .originals[name] else { return }
                typealias Fn = @convention(c) (
                    AnyObject, Selector, AnyObject?) -> Void
                unsafeBitCast(imp, to: Fn.self)(
                    obj, sel, settings)
            }
            method_setImplementation(
                method, imp_implementationWithBlock(block))
        }
        installed = true
        lcSetGoLog("appSwitcher borrow guard installed")
    }
}

// MARK: - App切换器/后台卡片 (ZC 呈现, 静态截图卡)

/// App切换器/后台卡片 (1.28.7): ZC borrow-in-place.
/// Cards ARE the guest windows: they never leave
/// windowHostingView, only center/transform scale
/// them into cards (bounds untouched, so the guest
/// scene never relayouts). Backdrop blur sits at
/// the bottom of hostingView (ZC), titles/gestures
/// live in the transparent overlay window above.
/// 1.28.5 static snapshots were black because
/// drawHierarchy cannot capture the remote
/// layer-host guest content.
/// 1.28.22: direction gate for the deck scroll
/// pan WITHOUT touching its delegate. 1.28.21 set
/// scroll.panGestureRecognizer.delegate = VC and
/// crashed on device: "UIScrollView's built-in pan
/// gesture recognizer must have its scroll view as
/// its delegate." The scroll view IS the delegate;
/// overriding the delegate callback in a subclass
/// keeps that true while gating vertical swipes
/// to cardPan. Translation, not velocity (fast
/// flick velocity sample can read near zero).
final class LCSetGoSwitcherScrollView: UIScrollView {
    // 1.28.23: NO direction gate here. Returning
    // false from gestureRecognizerShouldBegin
    // FAILS the recognizer for the whole touch.
    // At begin time translation is only the first
    // movement sample; an immediate swipe whose
    // first sample lands diagonal (y between x
    // and 1.2x) was rejected by BOTH gates
    // (scroll: x>=y, cardPan: y>1.2x) and nothing
    // moved until the finger paused and a new
    // touch/sample settled (Jonny: 立马滑动不
    // 跟手, 必须停留). Both pans now begin
    // together; axis is locked in the handlers
    // once travel is unambiguous.
}

final class LCSetGoSwitcherVC: UIViewController,
    UIScrollViewDelegate, UIGestureRecognizerDelegate {
    var onDismiss: ((Bool) -> Void)?
    private var entries: [LCSetGoQuickDock.Entry]
    private let scroll = LCSetGoSwitcherScrollView()
    private var titleIcons: [UIImageView] = []
    private var titleLabels: [UILabel] = []
    private var titleNameWidths: [CGFloat] = []
    private var dragOffsets: [CGFloat] = []
    private var cardRects: [CGRect] = []
    private var cardZ: [Int] = []
    private var startPage = 0
    private var didInitialOffset = false
    private var layout: LCSetGoSwitcherLayout?
    private var backdrop: [UIView] = []
    private var assertTimer: Timer?
    private var panIndex: Int?
    private var panAxisVertical: Bool?
    private var panStartOffset: CGFloat = 0
    // 1.28.24: opaque matte backdrop, always on.
    // No blur view / no effect toggle: turning the
    // blur off during scroll (1.28.23) left only a
    // 0.18 dim over the desktop = 透底, and the
    // swipe-up close fade flashed white/desktop.
    private var backdropView: UIView?
    // Cached geometry for the scroll fast path:
    // recomputed only on full layout, never per
    // scroll tick.
    private var cachedHostingDelta = CGPoint.zero
    private var cachedAspects: [CGFloat] = []
    // 1.28.28: direct-transform scroll state.
    // Base center/ref width captured at full
    // layout; scrollTick computes the whole
    // transform (scale+translation) in one
    // write, no accumulation, no rest snap.
    private var baseCenters: [CGPoint] = []
    private var refWidths: [CGFloat] = []
    private var lastLayoutSize = CGSize.zero
    private var lastTitleAlpha: [CGFloat] = []
    // 1.28.34: last scale actually written to
    // each live card during scroll (quantized).
    private var lastScrollScale: [CGFloat] = []
    private var snapAnimating = false
    // 1.28.38: settle scale animation in
    // flight; assertTimer/capturePosters
    // must not fight it, and layoutCards
    // during settle must not write the
    // exact transform before the captured
    // visual transform (double-write pop).
    private var settleAnimating = false
    private var settleGeneration = 0
    private var suppressTransformWrite = false
    // 1.28.35: vertical card-drag updates
    // coalesced to vsync (120Hz link).
    private var panLink: CADisplayLink?
    private var pendingTick = false
    // 1.28.35 static posters (FloatingMenu
    // LCOrbitTaskCard.staticPoster +
    // _SuppressRemoteLayers + activePreviewOnly
    // mechanism, strings-verified): live
    // CALayerHost cards compositing masked at
    // fullscreen bounds every frame is the
    // remaining hitch; reference switchers move
    // a static poster and suppress remote layers
    // while scrolling. Capture ONCE per deck
    // open (not per scroll: 1.28.25 crashed on
    // repeated snapshotView rounds), reuse for
    // every swipe, live cards back at rest.
    private var posters: [UIView?] = []
    private var posterBase: [CGRect] = []
    // 1.28.37: poster scale frozen at activation
    // to match the live card's frozen scale.
    private var posterFrozenScale: [CGFloat] = []
    private var postersActive = false
    // 1.28.34 title base frames (full layout);
    // scroll moves titles by transform only.
    private var titleBaseIcon: [CGRect] = []
    private var titleBaseName: [CGRect] = []
    private var stillViews: [UIView?] = []
    private var scrollStillsActive = false
    private var savedOffset: CGFloat?
    private var cardPan: UIPanGestureRecognizer?
    private var closingUUIDs: Set<String> = []
    private var restored = false

    private final class Borrowed {
        weak var view: UIView?
        var center = CGPoint.zero
        var boundsSize = CGSize.zero
        // 1.28.29: boundsSize is the NORMALIZED
        // (maximized) size used for card scale;
        // restoreBoundsSize is what the window
        // actually had at borrow (windowed guests
        // are 320pt wide: scale=335/320>1 made
        // card content look 100%+ / cropped,
        // Jonny 1.28.28 video).
        var restoreBoundsSize = CGSize.zero
        var boundsOrigin = CGPoint.zero
        var anchorPoint = CGPoint(x: 0.5, y: 0.5)
        // 1.28.27: scene-holder chain frames at
        // borrow time. Host rewrites borrowed
        // bounds to the card frame; the stack
        // then shrinks the scene holder, and
        // nothing restored it -> content tiny
        // at top, huge black bottom (Jonny
        // 1.28.26 screenshot).
        var sceneFrames: [(UIView, CGRect)] = []
        var restoreSceneFrames: [(UIView, CGRect)] = []
        var transform = CGAffineTransform.identity
        var alpha: CGFloat = 1
        var hidden = false
        var interaction = true
        var cornerRadius: CGFloat = 0
        var masksToBounds = false
        var zPosition: CGFloat = 0
        var subHidden: [(UIView, Bool)] = []
        var subAlpha: [(UIView, CGFloat)] = []
        var borderWidth: CGFloat = 0
        var savedLayerHitTesting =
            NSMapTable<CALayer, NSNumber>(
                keyOptions: .weakMemory,
                valueOptions: .strongMemory)
    }
    private var borrowed: [Borrowed] = []

    init(entries: [LCSetGoQuickDock.Entry]) {
        self.entries = entries
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("unused") }

    override func loadView() {
        let v = UIView()
        v.backgroundColor = .clear
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        installBackdrop()
        scroll.delegate = self
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.decelerationRate = .fast
        scroll.bounces = true
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.backgroundColor = .clear
        // 1.28.21 follow-finger: no touch delay
        // anywhere in the chain. delaysContentTouches
        // (default true) held touches ~150ms before
        // content saw them; combined with the old
        // require(toFail:) below, a press-and-swipe
        // immediately did nothing until the finger
        // paused (Jonny). canCancel stays true so a
        // scroll can still cancel a tap in progress.
        scroll.delaysContentTouches = false
        scroll.canCancelContentTouches = true
        scroll.panGestureRecognizer.delaysTouchesBegan = false
        scroll.panGestureRecognizer.delaysTouchesEnded = false
        // 1.28.43: native pan drives horizontal
        // (ZC route, study-approved). 1.28.32
        // disabled it over the start dead zone
        // and hand-drove offset from cardPan;
        // three stacked attenuations (drag
        // resistance + tanh asymptote + edge
        // blend) collapsed gain at both ends
        // and no parameter round fixed the
        // hitch. System tracking is 1:1 inside
        // bounds, rubber-band overscroll and
        // velocity-continuous snap are free.
        // Dead zone needs device re-check; ZC
        // same geometry on native pan is the
        // evidence it is acceptable.
        scroll.isDirectionalLockEnabled = true
        // NOTE: never set panGestureRecognizer.delegate
        // (crash, see LCSetGoSwitcherScrollView).
        view.addSubview(scroll)
        // Direction-gated race instead of
        // require(toFail:): scroll pan only begins
        // on horizontal-dominant velocity, cardPan
        // only on vertical (gestureRecognizer-
        // ShouldBegin). Neither waits for the other
        // to fail, so horizontal travel starts with
        // the finger; simultaneous stays false, the
        // first recognizer to begin wins.
        let pan = UIPanGestureRecognizer(
            target: self, action: #selector(cardPanned(_:)))
        pan.delegate = self
        pan.delaysTouchesBegan = false
        pan.delaysTouchesEnded = false
        pan.cancelsTouchesInView = false
        cardPan = pan
        view.addGestureRecognizer(pan)
        let tap = UITapGestureRecognizer(
            target: self, action: #selector(overlayTapped(_:)))
        tap.delegate = self
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        view.addGestureRecognizer(tap)
        for entry in entries {
            borrowed.append(borrow(entry))
            let icon = UIImageView()
            icon.contentMode = .scaleAspectFill
            icon.clipsToBounds = true
            icon.layer.cornerRadius =
                LCSetGoSwitcherMetrics.titleIconCornerRadius
            icon.layer.cornerCurve = .continuous
            icon.image = LCSetGoQuickDock.icon(
                name: entry.name, uuid: entry.uuid)
            titleIcons.append(icon)
            view.addSubview(icon)
            let label = UILabel()
            label.text = entry.name
            label.textColor = .white
            label.font = .systemFont(ofSize: 17, weight: .semibold)
            label.lineBreakMode = .byTruncatingTail
            titleLabels.append(label)
            titleNameWidths.append(
                (entry.name as NSString).size(
                    withAttributes: [.font: label.font!]).width)
            view.addSubview(label)
            dragOffsets.append(0)
            baseCenters.append(.zero)
            refWidths.append(0)
            lastTitleAlpha.append(-1)
            lastScrollScale.append(0)
            posterFrozenScale.append(0)
            titleBaseIcon.append(.zero)
            titleBaseName.append(.zero)
            cardRects.append(.zero)
            cardZ.append(0)
        }
        // Initial page synchronously BEFORE first
        // display: second-last centered, newest
        // peeking right (A B C D -> C center, D
        // right). The old async set showed page A
        // first then jumped (1.28.16).
        startPage = max(entries.count - 2, 0)
        didInitialOffset = false
        layoutCards()
        DispatchQueue.main.async { [weak self] in
            self?.capturePosters()
        }
        // Assert patrol (ZC watchdog): if the host
        // scene reclaims a borrowed window's frame,
        // put the card placement back.
        assertTimer = Timer.scheduledTimer(
            withTimeInterval: 0.5, repeats: true
        ) { [weak self] _ in
            guard let self, !restored,
                  panIndex == nil, !snapAnimating,
                  !settleAnimating,
                  !scroll.isDragging,
                  !scroll.isDecelerating,
                  closingUUIDs.isEmpty else { return }
            if geometryDrifted() { layoutCards() }
        }
        assertTimer?.tolerance = 0.2
        lcSetGoLog("appSwitcher borrow live cards=\(entries.count)")
        // 1.28.21: LC backgrounded with deck open
        // messed the cards up (tiny content at top,
        // black below, wrong scale): while borrowed
        // windows sat center/transform-scaled, the
        // host background layout + remote-layer
        // disconnect rewrote their geometry, and the
        // 1.28.19 foreground wake could not undo it.
        // Clean restore instead: close the deck and
        // put every borrowed window back BEFORE
        // suspend, at willResignActive (earliest
        // signal, also covers shade/alerts like the
        // native switcher). didEnterBackground is
        // the belt-and-braces second signal.
        // 1.28.23 (Jonny): background close was
        // hiding the bug. Deck stays open across
        // background: stills captured before
        // resign, shown on foreground while live
        // windows wake/reconnect + geometry is
        // re-asserted, then stills fade out.
        NotificationCenter.default.addObserver(
            self, selector: #selector(appBackgrounded),
            name: UIApplication.willResignActiveNotification,
            object: nil)
        // 1.28.29: willEnterForeground fires
        // BEFORE first frame / didBecomeActive.
        // Host scene-settings diff on return calls
        // Decorated updateMaximized/WindowedFrame
        // which rewrites view.frame fullscreen;
        // restoring only at didBecomeActive was
        // one frame too late = flash (Jonny).
        NotificationCenter.default.addObserver(
            self, selector: #selector(appForegrounded),
            name: UIApplication.willEnterForegroundNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(appForegrounded),
            name: UIApplication.didBecomeActiveNotification,
            object: nil)
        LCSetGoSwitcherBorrowGuard.install()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        restoreBorrowed()
    }

    @objc private func appBackgrounded() {
        guard !restored else { return }
        savedOffset = scroll.contentOffset.x
        // 1.28.26: no snapshot on resign either.
        lcSetGoLog("appSwitcher background keep open no-stills=\(stillViews.compactMap { $0 }.count) offset=\(savedOffset ?? -1)")
    }

    private var lastForegroundAt = Date.distantPast
    @objc private func appForegrounded() {
        guard !restored else { return }
        // willEnterForeground + didBecomeActive
        // both fire: first does wake+layout
        // synchronously pre-frame, second only
        // drift-checks (no second wake/flash).
        if Date().timeIntervalSince(lastForegroundAt) < 1 {
            if geometryDrifted() { layoutCards() }
            return
        }
        lastForegroundAt = Date()
        // Reassert card geometry FIRST, before
        // wake triggers host settings updates.
        layoutCards()
        scrollStillsActive = false
        // 1.28.28: ONE wake + ONE layout. The old
        // path ran layoutCards 6 times (2 sync,
        // 3 delayed, 1 still-fade completion),
        // each rewriting bounds.origin/transform/
        // cornerRadius/title alpha on live remote
        // layers = flash + content jump on return
        // (Jonny video). Wake once (scene must
        // reconnect), layout once, then a single
        // drift check that only relayouts if the
        // host actually moved something.
        if let savedOffset,
           abs(scroll.contentOffset.x - savedOffset) > 0.01 {
            scroll.contentOffset.x = savedOffset
        }
        for (i, entry) in entries.enumerated() {
            guard let v = entry.view else { continue }
            if v.isHidden { v.isHidden = false }
            if v.alpha != 1 { v.alpha = 1 }
            if i < borrowed.count {
                for (sub, _) in borrowed[i].subHidden
                where sub.isHidden {
                    sub.isHidden = false
                }
                for (sub, _) in borrowed[i].subAlpha
                where sub.alpha != 0 {
                    sub.alpha = 0
                }
                suppressLayerInput(borrowed[i])
            }
            if let vc = v.perform(
                Selector(("_viewDelegate")))?
                .takeUnretainedValue() as? NSObject {
                let woke = lcSetGoWakeScene(vc)
                lcSetGoLog("appSwitcher foreground wake name=\(entry.name) woke=\(woke) idx=\(i)")
            }
        }
        layoutCards()
        DispatchQueue.main.async { [weak self] in
            self?.capturePosters()
        }
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.4) { [weak self] in
            guard let self, !restored,
                  geometryDrifted() else { return }
            layoutCards()
        }
    }

    /// Cheap drift probe: host rewrote borrowed
    /// bounds or scene-holder frames while we
    /// were not looking. No writes.
    private func geometryDrifted() -> Bool {
        for (i, entry) in entries.enumerated() {
            guard let v = entry.view,
                  i < borrowed.count else { continue }
            let ref = borrowed[i].boundsSize
            // 1.28.38: 2pt epsilon. 0.5/1pt still
            // let assertTimer (0.5s) fight host
            // sub-point bounds/scene rewrites:
            // layoutCards rewrote bounds/scene
            // frames, guest reflowed, content
            // scale shook periodically (Jonny:
            // 缩放一直在抖). Real host reclaim
            // (card-frame bounds, shrunk scene)
            // is tens of points, still caught.
            if ref.width > 10,
               abs(v.bounds.width - ref.width) > 2
                || abs(v.bounds.height - ref.height) > 2 {
                return true
            }
            for (holder, frame) in borrowed[i].sceneFrames
            where abs(holder.frame.minX - frame.minX) > 2
                || abs(holder.frame.minY - frame.minY) > 2
                || abs(holder.frame.width - frame.width) > 2
                || abs(holder.frame.height - frame.height) > 2 {
                return true
            }
        }
        return false
    }

    /// 1.28.26 SAFETY: snapshot-view on LC
    /// CALayerHost remote layers crashed LC
    /// (1.28.25: x4 stills per scroll/background,
    /// repeated, then LC restart in addon.log).
    /// ZC host tolerates it; LC host does not.
    /// Fail closed: NO stills ever. Live cards
    /// move by transform only (scrollTick).
    /// stillViews stays empty (cap = 0).
    private func captureStills() {
        // Intentionally empty. Do not re-add
        // snapshot-view/drawHierarchy here.
    }

    private func beginScrollStills() {
        scrollStillsActive = false
    }

    private func endScrollStills() {
        scrollStillsActive = false
        for entry in entries where entry.view?.isHidden == true { entry.view?.isHidden = false }
        for v in stillViews { v?.removeFromSuperview() }
        stillViews = []
    }

    private func installBackdrop() {
        guard let hosting = LCSetGoQuickDock.hostingView()
        else {
            lcSetGoLog("appSwitcher backdrop FAIL no hosting")
            return
        }
        // Opaque matte dark, inserted under every
        // guest window in hosting. Alpha 1 always:
        // scroll, swipe-up close fade and rest all
        // reveal this, never the desktop (透底 /
        // white flash, Jonny 1.28.23).
        let matte = UIView(frame: hosting.bounds)
        matte.backgroundColor =
            UIColor(red: 0.07, green: 0.07,
                    blue: 0.08, alpha: 1)
        matte.isOpaque = true
        matte.autoresizingMask =
            [.flexibleWidth, .flexibleHeight]
        matte.isUserInteractionEnabled = false
        hosting.insertSubview(matte, at: 0)
        backdrop = [matte]
        backdropView = matte
    }

    private func borrow(
        _ entry: LCSetGoQuickDock.Entry
    ) -> Borrowed {
        let b = Borrowed()
        guard let v = entry.view else { return b }
        b.view = v
        b.center = v.center
        b.boundsSize = v.bounds.size
        b.restoreBoundsSize = v.bounds.size
        b.boundsOrigin = v.bounds.origin
        b.anchorPoint = v.layer.anchorPoint
        // Card math assumes center-anchored
        // scale: visual rect = center +-
        // bounds*scale/2. A non-center anchor
        // offsets/shrinks content inside the
        // card. layoutCards sets center right
        // after borrow, so no visual jump.
        v.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        b.transform = v.transform
        b.alpha = v.alpha
        b.hidden = v.isHidden
        b.interaction = v.isUserInteractionEnabled
        b.cornerRadius = v.layer.cornerRadius
        b.masksToBounds = v.layer.masksToBounds
        b.zPosition = v.layer.zPosition
        b.borderWidth = v.layer.borderWidth
        v.layer.borderWidth = 0
        // Hide decoration (window bar, resize handle,
        // Set capsule); keep the scene content view:
        // the subview whose delegate is the
        // AppSceneViewController, else the largest.
        var sceneView: UIView?
        for sub in v.subviews {
            if let vc = sub.perform(Selector(("_viewDelegate")))?
                .takeUnretainedValue() as? UIViewController,
               NSStringFromClass(type(of: vc))
                .hasSuffix("AppSceneViewController") {
                sceneView = sub
            }
        }
        if sceneView == nil {
            sceneView = v.subviews.max {
                $0.bounds.width * $0.bounds.height
                    < $1.bounds.width * $1.bounds.height
            }
        }
        var sceneHolders = Set<ObjectIdentifier>()
        var holder = sceneView
        while let current = holder, current !== v {
            sceneHolders.insert(ObjectIdentifier(current))
            holder = current.superview
        }
        var holderWalk = sceneView
        while let current = holderWalk, current !== v {
            b.sceneFrames.append((current, current.frame))
            holderWalk = current.superview
        }
        // 1.28.29 normalize: native/ZC cards are
        // a FULLSCREEN guest shrunk by transform.
        // A windowed guest (320x524) scaled to a
        // 335pt card is scale>1: UI at original
        // size, looks huge/cropped. Expand bounds
        // to maximized size first (stack +
        // constraints resize scene holder, host
        // debounced settings update reflows guest
        // to fullscreen logical size), then card
        // scale = 335/430 = 0.78 like native.
        // Restore puts original bounds back.
        let screen = UIScreen.main.bounds.size
        if screen.width > 10,
           v.bounds.width < screen.width * 0.9 {
            let safe = v.window?.safeAreaInsets
                ?? UIEdgeInsets(top: 59, left: 0,
                                bottom: 34, right: 0)
            let target = CGSize(
                width: screen.width,
                height: screen.height
                    - safe.top - safe.bottom)
            v.bounds.size = target
            b.boundsSize = target
            b.restoreSceneFrames = b.sceneFrames
            b.sceneFrames = b.sceneFrames.map {
                (holder, frame) in
                (holder, CGRect(
                    x: 0, y: frame.origin.y,
                    width: target.width,
                    height: target.height
                        - frame.origin.y))
            }
            for (holder, frame) in b.sceneFrames {
                holder.frame = frame
            }
            v.setNeedsLayout()
            v.layoutIfNeeded()
            lcSetGoLog("appSwitcher normalize name=\(entry.name) from=\(b.restoreBoundsSize) to=\(target)")
        }
        lcSetGoLog("appSwitcher borrow name=\(entry.name) bounds=\(b.boundsSize) screen=\(screen)")
        for sub in v.subviews
        where !sceneHolders.contains(ObjectIdentifier(sub)) {
            // Alpha, NOT isHidden: v is a UIStackView,
            // hiding arranged subviews (navBar/content)
            // relayouts the stack and the guest scene
            // gets resized/cropped inside the card
            // (ZC Decorated scene fills the view; LC
            // scene is constraint-pinned top+44).
            if !b.subAlpha.contains(where: { $0.0 === sub }) { b.subAlpha.append((sub, sub.alpha)) }
            sub.alpha = 0
        }
        // Traffic-light capsule must not show in
        // the deck even if it sits inside the
        // scene holder chain.
        func hideCapsules(_ view: UIView) {
            for sub in view.subviews {
                if NSStringFromClass(type(of: sub))
                    .contains("TrafficCapsule") {
                    if !b.subAlpha.contains(where: { $0.0 === sub }) { b.subAlpha.append((sub, sub.alpha)) }
                    sub.alpha = 0
                }
                hideCapsules(sub)
            }
        }
        hideCapsules(v)
        v.layer.removeAllAnimations()
        v.isUserInteractionEnabled = false
        // ZC suppressLayerInput: a hosted scene
        // still receives touches at its Core
        // Animation context even with interaction
        // off and the overlay above it (guest
        // scrolled under the finger, deck stood
        // still). Silence the window layer and
        // every CALayerHost layer under it.
        suppressLayerInput(b)
        v.isHidden = false
        v.alpha = 1
        // Whole scene chain visible (a hidden/
        // alpha-0 link in the chain = black card
        // even though the top view is shown).
        var chain = sceneView
        while let current = chain {
            if current !== v {
                if !b.subHidden.contains(where: { $0.0 === current }) { b.subHidden.append((current, current.isHidden)) }
            }
            current.isHidden = false
            if current.alpha < 1 { current.alpha = 1 }
            if current === v { break }
            chain = current.superview
        }
        // Wake the guest scene: a minimized guest's
        // remote layer stays black until its scene
        // is foregrounded again (ZC reconnect wait;
        // here presenter activate + foreground
        // settings, fail-closed in ObjC helper).
        if let vc = v.perform(Selector(("_viewDelegate")))?
            .takeUnretainedValue() as? NSObject {
            let woke = lcSetGoWakeScene(vc)
            lcSetGoLog("appSwitcher wake name=\(entry.name) hidden=\(b.hidden) woke=\(woke)")
        }
        v.layer.masksToBounds = true
        v.layer.cornerCurve = .continuous
        return b
    }

    /// ZC zcSetLayerAllowsHitTesting: the layer's
    /// own hit-testing switch, via runtime IMPs.
    @discardableResult
    private func setLayerAllowsHitTesting(
        _ layer: CALayer, _ allows: Bool,
        savingInto saved: NSMapTable<CALayer, NSNumber>?
    ) -> Bool {
        typealias GetIMP = @convention(c)
            (AnyObject, Selector) -> Bool
        typealias SetIMP = @convention(c)
            (AnyObject, Selector, Bool) -> Void
        let get = Selector(("allowsHitTesting"))
        let set = Selector(("setAllowsHitTesting:"))
        guard layer.responds(to: get),
              layer.responds(to: set),
              let getIMP = layer.method(for: get),
              let setIMP = layer.method(for: set)
        else { return false }
        if let saved,
           saved.object(forKey: layer) == nil {
            saved.setObject(
                NSNumber(value: unsafeBitCast(
                    getIMP, to: GetIMP.self)(layer, get)),
                forKey: layer)
        }
        unsafeBitCast(setIMP, to: SetIMP.self)(
            layer, set, allows)
        return true
    }

    private func suppressLayerInput(_ b: Borrowed) {
        guard let v = b.view else { return }
        var silenced = 0
        var remote = 0
        if setLayerAllowsHitTesting(
            v.layer, false,
            savingInto: b.savedLayerHitTesting) {
            silenced += 1
        }
        let hostClass: AnyClass? =
            NSClassFromString("CALayerHost")
        func walk(_ layer: CALayer) {
            for child in layer.sublayers ?? [] {
                if let hostClass,
                   child.isKind(of: hostClass),
                   setLayerAllowsHitTesting(
                    child, false,
                    savingInto: b.savedLayerHitTesting) {
                    silenced += 1
                    remote += 1
                }
                walk(child)
            }
        }
        walk(v.layer)
        lcSetGoLog("appSwitcher suppress layers=\(silenced) remote=\(remote)")
    }

    private func restoreLayerInput(_ b: Borrowed) {
        let saved = b.savedLayerHitTesting
        let keys = saved.keyEnumerator()
        while let layer = keys.nextObject() as? CALayer {
            guard let was = saved.object(forKey: layer)
            else { continue }
            setLayerAllowsHitTesting(
                layer, was.boolValue, savingInto: nil)
        }
        saved.removeAllObjects()
    }

    func restoreBorrowed() {
        guard !restored else { return }
        restored = true
        setPostersActive(false)
        for v in posters { v?.removeFromSuperview() }
        posters = []
        stopPanLink(applyPending: false)
        assertTimer?.invalidate()
        assertTimer = nil
        for v in stillViews { v?.removeFromSuperview() }
        stillViews = []
        for b in borrowed {
            guard let v = b.view else { continue }
            v.layer.removeAllAnimations()
            // 1.28.25 full restore: bounds may have
            // been rewritten by host background
            // layout; center/transform alone left
            // tiny/black guest content.
            let restoreSize = b.restoreBoundsSize.width > 10
                ? b.restoreBoundsSize : b.boundsSize
            if restoreSize.width > 10,
               abs(v.bounds.width - restoreSize.width) > 1
                || abs(v.bounds.height - restoreSize.height) > 1 {
                v.bounds.size = restoreSize
            }
            v.bounds.origin = b.boundsOrigin
            for (holder, frame) in
                (b.restoreSceneFrames.isEmpty
                    ? b.sceneFrames
                    : b.restoreSceneFrames) {
                if holder.frame != frame {
                    holder.frame = frame
                }
            }
            v.layer.anchorPoint = b.anchorPoint
            v.center = b.center
            v.transform = b.transform
            v.alpha = b.alpha
            v.isHidden = b.hidden
            v.isUserInteractionEnabled = b.interaction
            v.layer.cornerRadius = b.cornerRadius
            v.layer.masksToBounds = b.masksToBounds
            v.layer.zPosition = b.zPosition
            for (sub, wasHidden) in b.subHidden {
                sub.isHidden = wasHidden
            }
            for (sub, wasAlpha) in b.subAlpha {
                sub.alpha = wasAlpha
            }
            v.layer.borderWidth = b.borderWidth
            restoreLayerInput(b)
            if !b.hidden, b.alpha > 0.1,
               let vc = v.perform(Selector(("_viewDelegate")))?
                .takeUnretainedValue() as? NSObject {
                _ = lcSetGoWakeScene(vc)
            }
            lcSetGoLog("appSwitcher restore center=\(v.center) bounds=\(v.bounds.size) alpha=\(v.alpha) hidden=\(v.isHidden)")
        }
        for v in backdrop { v.removeFromSuperview() }
        backdrop = []
        backdropView = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 1.28.28: full layout only on size change.
        // Layout passes fire for title frame writes
        // etc.; each one used to rewrite every
        // borrowed window (bounds/transform/corner)
        // mid-scroll = jank.
        if view.bounds.size != lastLayoutSize {
            layoutCards()
        }
    }

    private func currentLayout() -> LCSetGoSwitcherLayout {
        LCSetGoSwitcherLayout(
            screenSize: view.bounds.size,
            safeTop: view.safeAreaInsets.top,
            safeBottom: view.safeAreaInsets.bottom,
            cardCount: entries.count)
    }

    private func layoutCards() {
        guard view.bounds.width > 0, !entries.isEmpty,
              !restored else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        lastLayoutSize = view.bounds.size
        let layout = currentLayout()
        self.layout = layout
        if scroll.frame != view.bounds {
            scroll.frame = view.bounds
        }
        let contentSize = CGSize(
            width: layout.contentWidth,
            height: view.bounds.height)
        if scroll.contentSize != contentSize {
            scroll.contentSize = contentSize
        }
        if !didInitialOffset {
            didInitialOffset = true
            scroll.contentOffset = CGPoint(
                x: layout.offset(forPage: startPage), y: 0)
        }
        let pageFloat = layout.pageFloat(
            forOffset: scroll.contentOffset.x)
        let hosting = LCSetGoQuickDock.hostingView()
        // Hosting conversion delta once per tick,
        // not per card.
        var hostingDelta = CGPoint.zero
        if let hosting {
            let originInWindow = view.convert(
                CGPoint.zero, to: nil)
            let originInHosting = hosting.convert(
                originInWindow, from: nil)
            hostingDelta = originInHosting
        }
        cachedHostingDelta = hostingDelta
        if let backdropView, let hosting,
           backdropView.frame != hosting.bounds {
            backdropView.frame = hosting.bounds
        }
        if cachedAspects.count != entries.count {
            cachedAspects = entries.indices.map {
                cardAspect($0)
            }
        }
        for (i, entry) in entries.enumerated() {
            let aspect = cachedAspects[i]
            let placed = layout.cardFrame(
                index: i, pageFloat: pageFloat, aspect: aspect)
            var rect = placed.rect
            rect.origin.y += dragOffsets[i]
            cardRects[i] = rect
            cardZ[i] = placed.zIndex
            if let v = entry.view, v.bounds.width > 10,
               !closingUUIDs.contains(entry.uuid) {
                // Re-assert visibility every layout:
                // borrow unhid once, host/scene could
                // re-hide a minimized guest and the
                // card stayed black (1.28.16).
                if v.isHidden, !scrollStillsActive, !postersActive {
                    v.isHidden = false
                }
                if v.alpha != 1, !postersActive {
                    v.alpha = 1
                }
                // 1.28.27 geometry: scale against
                // the ORIGINAL borrowed bounds
                // (full screen), never current
                // bounds. Host rewrites bounds to
                // the card frame while borrowed;
                // scaling off that double-shrinks
                // content inside the black card.
                let refSize = (i < borrowed.count
                    && borrowed[i].boundsSize.width > 10)
                    ? borrowed[i].boundsSize
                    : v.bounds.size
                // 1.28.38: 2pt epsilon (see
                // geometryDrifted): sub-point
                // bounds/scene writes reflow the
                // guest = periodic scale shake.
                if abs(v.bounds.width - refSize.width) > 2
                    || abs(v.bounds.height
                           - refSize.height) > 2 {
                    v.bounds.size = refSize
                    v.setNeedsLayout()
                }
                if i < borrowed.count {
                    if abs(v.bounds.origin.x
                           - borrowed[i].boundsOrigin.x) > 2
                        || abs(v.bounds.origin.y
                           - borrowed[i].boundsOrigin.y) > 2 {
                        v.bounds.origin =
                            borrowed[i].boundsOrigin
                    }
                    if v.layer.anchorPoint
                        != CGPoint(x: 0.5, y: 0.5) {
                        v.layer.anchorPoint =
                            CGPoint(x: 0.5, y: 0.5)
                    }
                    for (holder, frame)
                        in borrowed[i].sceneFrames
                        where abs(holder.frame.minX - frame.minX) > 2
                            || abs(holder.frame.minY - frame.minY) > 2
                            || abs(holder.frame.width - frame.width) > 2
                            || abs(holder.frame.height - frame.height) > 2 {
                        holder.frame = frame
                    }
                }
                // Uniform: rect aspect == ref
                // aspect (cardFrame aspect-fit),
                // so width scale == height scale
                // == cardWidth/screenWidth.
                let scale = rect.width / refSize.width
                    * placed.scale
                let center = CGPoint(
                    x: rect.midX + hostingDelta.x,
                    y: rect.midY + hostingDelta.y)
                // Jank: only touch center/transform
                // when actually moved; implicit CA
                // animations on live remote layers
                // every scroll tick dropped frames.
                if abs(v.center.x - center.x) > 0.01
                    || abs(v.center.y - center.y) > 0.01 {
                    v.center = center
                }
                // Pure scale at full layout; capture
                // base for scrollTick direct transform.
                baseCenters[i] = center
                refWidths[i] = refSize.width
                if i < lastScrollScale.count {
                    lastScrollScale[i] = scale
                }
                let t = CGAffineTransform(
                    scaleX: scale, y: scale)
                // 1.28.38: settle layout must not
                // write exact transform first
                // (then captured visual, then
                // animate = one-frame pop/抖).
                if !suppressTransformWrite
                    && (abs(v.transform.a - t.a) > 0.0001
                        || abs(v.transform.tx - t.tx) > 0.01
                        || abs(v.transform.ty - t.ty) > 0.01) {
                    v.transform = t
                }
                let cr = layout.cornerRadius
                    / max(scale, 0.01)
                if abs(v.layer.cornerRadius - cr) > 0.01 {
                    v.layer.cornerRadius = cr
                }
                if v.layer.zPosition != CGFloat(placed.zIndex) {
                    v.layer.zPosition = CGFloat(placed.zIndex)
                }
            }
            if i < stillViews.count, let still = stillViews[i] {
                still.frame = rect.offsetBy(
                    dx: hostingDelta.x, dy: hostingDelta.y)
                still.layer.zPosition =
                    CGFloat(placed.zIndex) + 0.5
            }
            let rel = CGFloat(i) - pageFloat
            let title = layout.titleFrame(
                cardRect: placed.rect, scale: placed.scale,
                rel: rel, nameWidth: titleNameWidths[i],
                dragOffsetY: dragOffsets[i])
            // Manual component check: transform
            // == pulls libswiftCoreGraphics
            // (1.28.28 trap), keep deps same set.
            if abs(titleIcons[i].transform.tx) > 0.01
                || abs(titleIcons[i].transform.ty) > 0.01 {
                titleIcons[i].transform =
                    CGAffineTransform(a: 1, b: 0, c: 0,
                                      d: 1, tx: 0, ty: 0)
            }
            if abs(titleLabels[i].transform.tx) > 0.01
                || abs(titleLabels[i].transform.ty) > 0.01 {
                titleLabels[i].transform =
                    CGAffineTransform(a: 1, b: 0, c: 0,
                                      d: 1, tx: 0, ty: 0)
            }
            if titleIcons[i].frame != title.iconFrame {
                titleIcons[i].frame = title.iconFrame
            }
            if titleLabels[i].frame != title.nameFrame {
                titleLabels[i].frame = title.nameFrame
            }
            if i < titleBaseIcon.count {
                titleBaseIcon[i] = title.iconFrame
                titleBaseName[i] = title.nameFrame
            }
            if abs(lastTitleAlpha[i] - title.alpha) > 0.01 {
                lastTitleAlpha[i] = title.alpha
                titleIcons[i].alpha = title.alpha
                titleLabels[i].alpha = title.alpha
            }
        }
    }

    /// 1.28.24 scroll fast path. The deck cards
    /// are borrowed windows in hosting, NOT in
    /// the scroll view, so every contentOffset
    /// tick used to run full layoutCards: fresh
    /// layout struct, hosting KVC lookup, view
    /// coordinate conversion, visibility
    /// re-asserts, title frame writes, and a
    /// scale/cornerRadius change on every live
    /// CALayerHost window (remote-layer resample
    /// per frame). That main-thread + render
    /// work per tick is the 不跟手 lag: offset
    /// moved with the finger, cards caught up
    /// a frame or more later.
    /// Fast path: cached layout/delta/aspects,
    /// contentOffset -> center.x only (1:1 with
    /// finger for rel>=0, stack fold left), no
    /// scale change while scrolling (scale is
    /// 1.8%/page, applied at rest by full
    /// layout), titles move by center/alpha.
    private func scrollTick() {
        guard let layout, !restored,
              cachedAspects.count == entries.count,
              baseCenters.count == entries.count
        else { layoutCards(); return }
        // 1.28.35: NO explicit CATransaction here.
        // begin/commit per gesture sample forced a
        // render-server flush mid-frame, several
        // times per vsync (pan callbacks are not
        // vsync-aligned) = 一顿一顿. UIView
        // transform/alpha writes outside an
        // animation block are already immediate
        // (no implicit CA animation to disable);
        // letting the runloop batch them at frame
        // end is the smooth path.
        let pageFloat = layout.pageFloat(
            forOffset: scroll.contentOffset.x)
        for i in entries.indices {
            if closingUUIDs.contains(entries[i].uuid) {
                continue
            }
            let rel = CGFloat(i) - pageFloat
            let placed = layout.cardFrame(
                index: i, pageFloat: pageFloat,
                aspect: cachedAspects[i])
            var rect = placed.rect
            rect.origin.y += dragOffsets[i]
            cardRects[i] = rect
            cardZ[i] = placed.zIndex
            // 1.28.34 per-frame cuts (Jonny: 滑动
            // 卡顿). Old tick wrote transform
            // (scale+translation) + zPosition +
            // title frames/alpha for EVERY card
            // every frame. On live CALayerHost
            // cards with masksToBounds+corner, a
            // scale change forces remote-layer
            // resample + offscreen clip per card
            // per frame; title frame writes force
            // label layout. Now:
            // - offscreen cards (rel>2.2 right,
            //   rel<-3.2 folded stack) get NO
            //   writes at all;
            // - scale frozen drag+snap (1.28.37,
            //   quantized snap steps shook);
            //   translation exact every frame,
            //   exact scale animated once at rest;
            // - zPosition is constant (index+2),
            //   set by full layout only;
            // - titles only where alpha>0
            //   (rel -0.45..1.65), alpha quantized.
            if postersActive, i < posters.count,
               let poster = posters[i],
               i < posterBase.count,
               posterBase[i].width > 10 {
                // 1.28.37: frozen poster scale.
                // Old ps=rect/posterBase ignored
                // placed.scale, so poster size !=
                // live size (pop on switch), and
                // any rect wobble scaled content.
                var ps: CGFloat = 1
                if i < posterFrozenScale.count,
                   posterFrozenScale[i] > 0 {
                    ps = posterFrozenScale[i]
                    // 1.28.38: during snap, ease
                    // poster scale toward exact
                    // placed.scale in the same
                    // motion (monotonic lerp, no
                    // steps); settle then has
                    // ~nothing left to animate.
                    if snapAnimating {
                        ps += (placed.scale - ps) * 0.35
                        if abs(placed.scale - ps) < 0.0002 {
                            ps = placed.scale
                        }
                        posterFrozenScale[i] = ps
                    }
                }
                let pdx = rect.midX - posterBase[i].midX
                let pdy = rect.midY - posterBase[i].midY
                if abs(poster.transform.a - ps) > 0.0001
                    || abs(poster.transform.tx - pdx) > 0.01
                    || abs(poster.transform.ty - pdy) > 0.01 {
                    poster.transform = CGAffineTransform(
                        a: ps, b: 0, c: 0, d: ps,
                        tx: pdx, ty: pdy)
                }
            } else if rel > -3.2, rel < 2.2,
               let v = entries[i].view,
               v.bounds.width > 10, refWidths[i] > 10 {
                // 1.28.37: scale FROZEN for the
                // whole drag AND snap (rigid
                // translation only). 1.28.34 froze
                // finger-down but snap updated
                // scale in 0.004 quantized steps;
                // spring overshoot crossed those
                // thresholds back and forth =
                // card shaking, content scaling
                // continuously (Jonny 1.28.36
                // video). Exact scale is reached
                // once at rest via a single
                // animated transform
                // (settleCardsAtRest), never steps.
                var scale = rect.width / refWidths[i]
                    * placed.scale
                if i < lastScrollScale.count,
                   lastScrollScale[i] > 0 {
                    // 1.28.38: finger drag rigid
                    // (frozen), snap eases scale
                    // toward exact concurrently
                    // with translation (monotonic
                    // lerp in the same transform
                    // write). Old: frozen through
                    // snap, then a second 0.22s
                    // settle scale animation after
                    // arrival = 缩放一直在动/抖.
                    if snapAnimating {
                        var eased = lastScrollScale[i]
                        eased += (scale - eased) * 0.35
                        if abs(scale - eased) < 0.0002 {
                            eased = scale
                        }
                        lastScrollScale[i] = eased
                        scale = eased
                    } else {
                        scale = lastScrollScale[i]
                    }
                } else if i < lastScrollScale.count {
                    lastScrollScale[i] = scale
                }
                let dx = rect.midX + cachedHostingDelta.x
                    - baseCenters[i].x
                let dy = rect.midY + cachedHostingDelta.y
                    - baseCenters[i].y
                let t = CGAffineTransform(
                    a: scale, b: 0, c: 0, d: scale,
                    tx: dx, ty: dy)
                if abs(v.transform.a - t.a) > 0.0001 || abs(v.transform.tx - t.tx) > 0.01 || abs(v.transform.ty - t.ty) > 0.01 { v.transform = t }
            }
            if rel > -0.45, rel < 1.65 {
                let title = layout.titleFrame(
                    cardRect: placed.rect,
                    scale: placed.scale, rel: rel,
                    nameWidth: titleNameWidths[i],
                    dragOffsetY: dragOffsets[i])
                // Transform translation, not frame:
                // frame writes force label layout
                // and can land a frame apart from
                // the card transform (title/card
                // desync = 割裂). Same rigid-body
                // move as the card, same tick.
                if i < titleBaseIcon.count,
                   titleBaseIcon[i] != .zero {
                    let idx = title.iconFrame.minX
                        - titleBaseIcon[i].minX
                    let idy = title.iconFrame.minY
                        - titleBaseIcon[i].minY
                    let it = CGAffineTransform(
                        a: 1, b: 0, c: 0, d: 1,
                        tx: idx, ty: idy)
                    if abs(titleIcons[i].transform.tx - it.tx) > 0.01 || abs(titleIcons[i].transform.ty - it.ty) > 0.01 {
                        titleIcons[i].transform = it
                    }
                    let ndx = title.nameFrame.minX
                        - titleBaseName[i].minX
                    let ndy = title.nameFrame.minY
                        - titleBaseName[i].minY
                    let nt = CGAffineTransform(
                        a: 1, b: 0, c: 0, d: 1,
                        tx: ndx, ty: ndy)
                    if abs(titleLabels[i].transform.tx - nt.tx) > 0.01 || abs(titleLabels[i].transform.ty - nt.ty) > 0.01 {
                        titleLabels[i].transform = nt
                    }
                }
                if abs(lastTitleAlpha[i] - title.alpha) > 0.001 {
                    lastTitleAlpha[i] = title.alpha
                    titleIcons[i].alpha = title.alpha
                    titleLabels[i].alpha = title.alpha
                }
            } else if lastTitleAlpha[i] != 0 {
                lastTitleAlpha[i] = 0
                titleIcons[i].alpha = 0
                titleLabels[i].alpha = 0
            }
        }
    }

    private func cardAspect(_ index: Int) -> CGFloat {
        if index < borrowed.count,
           borrowed[index].boundsSize.height > 10 {
            return borrowed[index].boundsSize.width
                / borrowed[index].boundsSize.height
        }
        guard index < entries.count,
              let v = entries[index].view,
              v.bounds.height > 10 else {
            return view.bounds.width / max(view.bounds.height, 1)
        }
        return v.bounds.width / v.bounds.height
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // Vertical card drag locked: deck must not
        // drift sideways under the finger.
        if panAxisVertical == true,
           abs(scrollView.contentOffset.x
               - panStartOffset) > 0.01 {
            scrollView.contentOffset.x = panStartOffset
            return
        }
        scrollTick()
    }
    func scrollViewDidEndDecelerating(
        _ scrollView: UIScrollView
    ) {
        snapAnimating = false
        settleCardsAtRest()
    }
    func scrollViewDidEndDragging(
        _ scrollView: UIScrollView,
        willDecelerate decelerate: Bool
    ) {
        if !decelerate {
            snapAnimating = false
            settleCardsAtRest()
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        guard let layout else { return }
        startPage = Int(layout.pageFloat(
            forOffset: scrollView.contentOffset.x).rounded())
        // Finger down: rigid translation (scale
        // frozen in scrollTick), posters move,
        // live remote layers suppressed.
        snapAnimating = false
        interruptSettleFreeze()
        setPostersActive(true)
        beginScrollStills()
    }

    func scrollViewWillEndDragging(
        _ scrollView: UIScrollView,
        withVelocity velocity: CGPoint,
        targetContentOffset: UnsafeMutablePointer<CGPoint>
    ) {
        // 1.28.43 native snap (ZC route):
        // .fast deceleration + retarget to the
        // snap page; system integrates velocity
        // continuously (no hand spring, no
        // velocity zeroing at the edges).
        // willEndDragging velocity is pt/ms,
        // snapPage threshold unit matches.
        guard let layout else { return }
        let pageFloat = layout.pageFloat(
            forOffset: scrollView.contentOffset.x)
        let page = layout.snapPage(
            pageFloat: pageFloat,
            velocity: velocity.x,
            startPage: startPage)
        targetContentOffset.pointee.x =
            layout.offset(forPage: page)
        // Deceleration/snap in flight: scrollTick
        // eases scale toward exact concurrently;
        // settle at rest is then ~nothing.
        snapAnimating =
            abs(targetContentOffset.pointee.x
                - scrollView.contentOffset.x) > 0.5
    }

    /// 1.28.37: rest settle. Scale was frozen
    /// through drag+snap; reach exact scale in
    /// ONE critically-damped transform animation
    /// per card (CA interpolates smoothly), not
    /// quantized steps during snap and not an
    /// instant pop at layoutCards. Capture the
    /// visual state first (poster if active:
    /// live transform is stale while suppressed),
    /// full-layout to exact, then animate from
    /// captured visual to exact. After this,
    /// nothing rewrites transform at rest
    /// (layoutCards change-only + drift epsilon).
    private func settleCardsAtRest() {
        // Parallel arrays, not tuples: a tuple
        // array pulled in CGFloat nominal metadata
        // (new undefined symbol vs 1.28.36).
        var capIndex: [Int] = []
        var capCenter: [CGPoint] = []
        var capScale: [CGFloat] = []
        for i in entries.indices
        where !closingUUIDs.contains(entries[i].uuid) {
            if postersActive, i < posters.count,
               let poster = posters[i],
               i < refWidths.count, refWidths[i] > 10 {
                capIndex.append(i)
                capCenter.append(CGPoint(
                    x: poster.center.x
                        + poster.transform.tx,
                    y: poster.center.y
                        + poster.transform.ty))
                capScale.append(
                    poster.bounds.width
                        * poster.transform.a
                        / refWidths[i])
            } else if let v = entries[i].view,
                      v.bounds.width > 10 {
                // No Optional<CGFloat> (map/??):
                // it pulled CGFloat nominal metadata
                // as a new undefined symbol.
                var tx = v.transform.tx
                var ty = v.transform.ty
                var sc = v.transform.a
                if let pres = v.layer.presentation() {
                    tx = CGFloat(pres.transform.m41)
                    ty = CGFloat(pres.transform.m42)
                    sc = CGFloat(pres.transform.m11)
                }
                capIndex.append(i)
                capCenter.append(CGPoint(
                    x: v.center.x + tx,
                    y: v.center.y + ty))
                capScale.append(sc)
            }
        }
        setPostersActive(false)
        endScrollStills()
        // 1.28.38: layout exact geometry but
        // suppress its transform write; old
        // order wrote exact, then captured
        // visual, then animated = pop/抖.
        // Snap already eased scale ~exact
        // (scrollTick lerp), so this settle
        // is now a tiny remainder, shorter.
        suppressTransformWrite = true
        layoutCards()
        suppressTransformWrite = false
        settleGeneration += 1
        let generation = settleGeneration
        var animating = false
        for k in capIndex.indices {
            let i = capIndex[k]
            guard i < entries.count,
                  let v = entries[i].view,
                  i < lastScrollScale.count,
                  lastScrollScale[i] > 0 else { continue }
            let exact = lastScrollScale[i]
            let centerOff = abs(capCenter[k].x - v.center.x)
                + abs(capCenter[k].y - v.center.y)
            guard abs(capScale[k] - exact) > 0.0005
                    || centerOff > 0.5
            else {
                // Already exact: one write only
                // if model transform is stale
                // (poster was moving, live not).
                let t = CGAffineTransform(
                    scaleX: exact, y: exact)
                if abs(v.transform.a - t.a) > 0.0001
                    || abs(v.transform.tx) > 0.01
                    || abs(v.transform.ty) > 0.01 {
                    v.transform = t
                }
                continue
            }
            animating = true
            v.transform = CGAffineTransform(
                a: capScale[k], b: 0, c: 0,
                d: capScale[k],
                tx: capCenter[k].x - v.center.x,
                ty: capCenter[k].y - v.center.y)
            UIView.animate(
                withDuration: 0.16, delay: 0,
                usingSpringWithDamping: 1,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction,
                          .beginFromCurrentState],
                animations: {
                    v.transform = CGAffineTransform(
                        scaleX: exact, y: exact)
                }, completion: { [weak self] _ in
                    guard let self,
                          settleGeneration == generation
                    else { return }
                    settleAnimating = false
                })
        }
        settleAnimating = animating
    }

    /// Topmost card under a point (title strip
    /// counts as part of its card), nil = blank.
    private func cardIndex(at point: CGPoint) -> Int? {
        var best: Int?
        var bestZ = Int.min
        for i in entries.indices {
            var rect = cardRects[i]
            rect.origin.y -= LCSetGoSwitcherMetrics.titleBarHeight
                + LCSetGoSwitcherMetrics.titleLift
            rect.size.height += LCSetGoSwitcherMetrics.titleBarHeight
                + LCSetGoSwitcherMetrics.titleLift
            if rect.contains(point), cardZ[i] >= bestZ {
                best = i
                bestZ = cardZ[i]
            }
        }
        return best
    }

    @objc private func overlayTapped(
        _ recognizer: UITapGestureRecognizer
    ) {
        endScrollStills()
        let point = recognizer.location(in: view)
        guard let index = cardIndex(at: point) else {
            lcSetGoLog("appSwitcher blank tap goHome")
            restoreBorrowed()
            onDismiss?(true)
            return
        }
        let uuid = entries[index].uuid
        lcSetGoLog("appSwitcher card tap switch uuid=\(uuid)")
        restoreBorrowed()
        onDismiss?(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            LCSetGoQuickDock.bringToFront(uuid: uuid)
        }
    }

    /// Sample a poster at low res; real guest
    /// content has bright/varied pixels, a failed
    /// remote-layer snapshot is (near) all black.
    private static func posterLooksReal(
        _ poster: UIView
    ) -> Bool {
        let size = CGSize(width: 24, height: 48)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(
            size: size, format: format).image { _ in
            poster.drawHierarchy(
                in: CGRect(origin: .zero, size: size),
                afterScreenUpdates: false)
        }
        guard let cg = image.cgImage,
              let data = cg.dataProvider?.data,
              let bytes = CFDataGetBytePtr(data)
        else { return false }
        let bpp = max(1, cg.bitsPerPixel / 8)
        let total = cg.width * cg.height
        guard total > 0 else { return false }
        var bright = 0
        var sum = 0
        for px in 0..<total {
            let o = px * bpp
            let r = Int(bytes[o])
            let g = bpp > 1 ? Int(bytes[o + 1]) : r
            let b = bpp > 2 ? Int(bytes[o + 2]) : r
            let lum = (r + g + b) / 3
            sum += lum
            if lum > 40 { bright += 1 }
        }
        // >2% non-dark pixels or mean > 12.
        return bright * 50 > total || sum / total > 12
    }

    private func capturePosters() {
        guard !restored, !postersActive else { return }
        // 1.28.37: never snapshot mid-drag/snap
        // (afterScreenUpdates hitch + poster swap
        // under the finger = jitter). Retry at rest.
        // 1.28.38: settle scale animation too.
        if panIndex != nil || snapAnimating
            || settleAnimating {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + 0.35) { [weak self] in
                self?.capturePosters()
            }
            return
        }
        for v in posters { v?.removeFromSuperview() }
        posters = []
        posterBase = []
        posterFrozenScale = Array(
            repeating: 0, count: entries.count)
        var captured = 0
        for i in entries.indices {
            var poster: UIView?
            if let v = entries[i].view,
               i < cardRects.count,
               cardRects[i].width > 10 {
                // 1.28.36: snapshotView of the
                // CALayerHost guest can come back
                // black (Jonny 1.28.35: sliding =
                // black cards, titles only).
                // afterScreenUpdates:true once per
                // deck, then VALIDATE pixels;
                // black poster is discarded and
                // the card stays live (vsync
                // coalescing still applies).
                // Reference FloatingMenu posters
                // are captured guest-side and read
                // from storage, not host snapshot.
                if let shot = v.snapshotView(
                    afterScreenUpdates: true),
                   Self.posterLooksReal(shot) {
                    poster = shot
                } else {
                    lcSetGoLog("appSwitcher poster black, live fallback i=\(i)")
                }
            }
            if let poster {
                poster.frame = cardRects[i]
                poster.isUserInteractionEnabled = false
                poster.layer.cornerRadius =
                    layout?.cornerRadius ?? 36
                poster.layer.cornerCurve = .continuous
                poster.layer.masksToBounds = true
                poster.isHidden = true
                // Below titles, above scroll/backdrop.
                view.insertSubview(poster, at: 1)
                captured += 1
            }
            posters.append(poster)
            posterBase.append(
                i < cardRects.count ? cardRects[i] : .zero)
        }
        lcSetGoLog("appSwitcher posters captured=\(captured)/\(entries.count)")
    }
    private func setPostersActive(_ active: Bool) {
        guard active != postersActive else { return }
        if active,
           !posters.contains(where: { $0 != nil }) {
            return
        }
        postersActive = active
        for i in entries.indices {
            if i < posters.count, let poster = posters[i] {
                poster.isHidden = !active
                if active {
                    poster.transform = CGAffineTransform(
                        a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)
                    poster.frame = cardRects[i]
                    if i < posterBase.count {
                        posterBase[i] = cardRects[i]
                    }
                    // 1.28.37: poster visual size =
                    // live visual size. Live scale is
                    // frozen (lastScrollScale =
                    // rect/ref * placed.scale at
                    // freeze); poster frame is the
                    // unscaled rect, so its frozen
                    // scale is placed.scale at freeze.
                    var baseScale: CGFloat = 1
                    if i < refWidths.count,
                       refWidths[i] > 10,
                       cardRects[i].width > 10 {
                        baseScale = cardRects[i].width
                            / refWidths[i]
                    }
                    var frozen: CGFloat = 1
                    if i < lastScrollScale.count,
                       lastScrollScale[i] > 0,
                       baseScale > 0 {
                        frozen = lastScrollScale[i]
                            / baseScale
                    }
                    if i < posterFrozenScale.count {
                        posterFrozenScale[i] = frozen
                    }
                    poster.transform = CGAffineTransform(
                        scaleX: frozen, y: frozen)
                }
            }
            // Suppress remote layers while posters
            // move; cards without a poster stay live.
            if i < posters.count, posters[i] != nil,
               let v = entries[i].view {
                // 1.28.39: alpha=0 was not enough:
                // host/scene alpha re-asserts could
                // resurrect the live remote layer
                // under the moving poster = double
                // content/title ghosting. Hard-hide;
                // layoutCards must not unhide while
                // posters are active (guard below).
                v.alpha = active ? 0 : 1
                v.isHidden = active
            }
        }
        // 1.28.39: poster/title/card same frame
        // at activation; waiting for the next
        // display-link tick left one frame with
        // poster at the stale rect.
        if active { scrollTick() }
    }

    // 1.28.35 vsync coalescing, kept for the
    // vertical card drag only (1.28.43:
    // horizontal is native scroll tracking,
    // already vsync-aligned by the system).
    // .changed records a pending tick; the
    // 120Hz CADisplayLink in .common modes
    // applies it once per vsync.
    private func startPanLink() {
        guard panLink == nil else { return }
        let link = CADisplayLink(
            target: self,
            selector: #selector(panLinkTick))
        // 1.28.39: default link rate is 60Hz;
        // on ProMotion the finger/screen run
        // 120Hz, so cards stepped every other
        // frame = 滑动很抖 (Jonny video).
        link.preferredFrameRateRange =
            CAFrameRateRange(minimum: 80,
                             maximum: 120,
                             preferred: 120)
        link.add(to: .main, forMode: .common)
        panLink = link
    }
    private func stopPanLink(applyPending: Bool) {
        panLink?.invalidate()
        panLink = nil
        if applyPending, pendingTick {
            scrollTick()
        }
        pendingTick = false
    }
    @objc private func panLinkTick() {
        if pendingTick {
            pendingTick = false
            scrollTick()
        }
    }

    /// Interrupt a rest-settle scale animation:
    /// freeze scale at the presentation value
    /// and rebase baseCenters so the next drag
    /// starts rigid from what is on screen
    /// (1.28.37/38; called from cardPan began
    /// and scroll willBeginDragging).
    private func interruptSettleFreeze() {
        settleAnimating = false
        settleGeneration += 1
        for i in entries.indices {
            guard let v = entries[i].view,
                  let keys = v.layer.animationKeys(),
                  !keys.isEmpty,
                  let pres = v.layer.presentation()
            else { continue }
            let t = pres.transform
            if i < lastScrollScale.count,
               t.m11 > 0 {
                lastScrollScale[i] = CGFloat(t.m11)
            }
            v.layer.removeAllAnimations()
            v.transform = CGAffineTransform(
                a: CGFloat(t.m11), b: CGFloat(t.m12),
                c: CGFloat(t.m21), d: CGFloat(t.m22),
                tx: CGFloat(t.m41), ty: CGFloat(t.m42))
            if i < baseCenters.count,
               i < cardRects.count {
                baseCenters[i] = CGPoint(
                    x: cardRects[i].midX
                        + cachedHostingDelta.x
                        - CGFloat(t.m41),
                    y: cardRects[i].midY
                        + cachedHostingDelta.y
                        - CGFloat(t.m42))
            }
        }
    }

    /// 1.28.43: cardPan is vertical-only
    /// (swipe-up close). Horizontal belongs
    /// to the native scroll pan; both begin
    /// together, axis locks once travel is
    /// unambiguous (>8pt). Horizontal lock =
    /// cardPan stands down, scroll drives.
    /// Vertical lock = scroll pan disabled
    /// for this touch so the deck cannot
    /// drift sideways, posters off (live
    /// card drags), offset pinned.
    @objc private func cardPanned(
        _ recognizer: UIPanGestureRecognizer
    ) {
        switch recognizer.state {
        case .began:
            panIndex = cardIndex(
                at: recognizer.location(in: view))
            panAxisVertical = nil
            panStartOffset = scroll.contentOffset.x
            interruptSettleFreeze()
            beginScrollStills()
        case .changed:
            guard let index = panIndex else { return }
            let t = recognizer.translation(in: view)
            if panAxisVertical == nil,
               abs(t.x) + abs(t.y) > 8 {
                panAxisVertical = abs(t.y) > abs(t.x)
                if panAxisVertical == true {
                    scroll.panGestureRecognizer
                        .isEnabled = false
                    if abs(scroll.contentOffset.x
                           - panStartOffset) > 0.01 {
                        scroll.contentOffset.x =
                            panStartOffset
                    }
                    setPostersActive(false)
                    endScrollStills()
                    layoutCards()
                }
            }
            guard panAxisVertical == true else { return }
            dragOffsets[index] = lcSetGoSwitcherResistedTravel(
                t.y, previewHeight: cardRects[index].height)
            pendingTick = true
            startPanLink()
        case .ended, .cancelled, .failed:
            stopPanLink(applyPending: true)
            scroll.panGestureRecognizer.isEnabled = true
            guard let index = panIndex else { return }
            let wasVertical = panAxisVertical == true
            panIndex = nil
            panAxisVertical = nil
            guard wasVertical else { return }
            let t = recognizer.translation(in: view)
            let v = recognizer.velocity(in: view)
            if lcSetGoSwitcherShouldClose(
                travel: t, startOffset: 0, velocityY: v.y,
                previewHeight: cardRects[index].height) {
                closeCard(index: index)
            } else {
                dragOffsets[index] = 0
                UIView.animate(
                    withDuration: 0.30, delay: 0,
                    usingSpringWithDamping: 1,
                    initialSpringVelocity: 0,
                    options: [.beginFromCurrentState,
                              .allowUserInteraction]) {
                    self.layoutCards()
                }
            }
        default:
            break
        }
    }

    private func closeCard(index: Int) {
        setPostersActive(false)
        // Backdrop stays opaque matte through the
        // fade: guest alpha -> 0 reveals dark
        // matte, not desktop/white (Jonny).
        if let backdropView {
            backdropView.alpha = 1
            backdropView.isHidden = false
            if let hosting =
                LCSetGoQuickDock.hostingView() {
                backdropView.frame = hosting.bounds
                hosting.insertSubview(backdropView, at: 0)
            }
        }
        let entry = entries[index]
        let uuid = entry.uuid
        lcSetGoLog("appSwitcher card close uuid=\(uuid)")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        closingUUIDs.insert(uuid)
        if index < stillViews.count {
            stillViews[index]?.removeFromSuperview()
            stillViews[index] = nil
        }
        let guest = entry.view
        UIView.animate(
            withDuration: 0.30, delay: 0,
            usingSpringWithDamping: 1,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState,
                      .allowUserInteraction],
            animations: {
                if let guest {
                    guest.transform = guest.transform
                        .translatedBy(
                            x: 0,
                            y: -guest.bounds.height * 1.1)
                    guest.alpha = 0
                }
                if index < self.titleIcons.count {
                    self.titleIcons[index].alpha = 0
                    self.titleLabels[index].alpha = 0
                }
            }, completion: { [weak self] _ in
                guard let self else { return }
                // Restore placement, then close via
                // QuickDock.close (hides first: no
                // curl on any exit).
                if index < borrowed.count {
                    let b = borrowed[index]
                    if let v = b.view {
                        v.layer.removeAllAnimations()
                        v.center = b.center
                        v.transform = b.transform
                        v.alpha = b.alpha
                        v.isHidden = b.hidden
                        v.isUserInteractionEnabled = b.interaction
                        v.layer.cornerRadius = b.cornerRadius
                        v.layer.masksToBounds = b.masksToBounds
                        v.layer.zPosition = b.zPosition
                        for (sub, wasHidden) in b.subHidden {
                            sub.isHidden = wasHidden
                        }
                        for (sub, wasAlpha) in b.subAlpha {
                            sub.alpha = wasAlpha
                        }
                        v.layer.borderWidth = b.borderWidth
                        restoreLayerInput(b)
                    }
                    borrowed.remove(at: index)
                }
                closingUUIDs.remove(uuid)
                LCSetGoQuickDock.close(uuid: uuid)
                if index < entries.count {
                    titleIcons[index].removeFromSuperview()
                    titleLabels[index].removeFromSuperview()
                    titleIcons.remove(at: index)
                    titleLabels.remove(at: index)
                    titleNameWidths.remove(at: index)
                    dragOffsets.remove(at: index)
                    if index < cachedAspects.count {
                        cachedAspects.remove(at: index)
                    }
                    if index < baseCenters.count {
                        baseCenters.remove(at: index)
                        refWidths.remove(at: index)
                        lastTitleAlpha.remove(at: index)
                    }
                    if index < lastScrollScale.count {
                        lastScrollScale.remove(at: index)
                    }
                    if index < titleBaseIcon.count {
                        titleBaseIcon.remove(at: index)
                        titleBaseName.remove(at: index)
                    }
                    cardRects.remove(at: index)
                    cardZ.remove(at: index)
                    if index < stillViews.count {
                        stillViews.remove(at: index)
                    }
                    if index < posters.count {
                        posters[index]?.removeFromSuperview()
                        posters.remove(at: index)
                    }
                    if index < posterBase.count {
                        posterBase.remove(at: index)
                    }
                    if index < posterFrozenScale.count {
                        posterFrozenScale.remove(at: index)
                    }
                    entries.remove(at: index)
                }
                if entries.isEmpty {
                    restoreBorrowed()
                    onDismiss?(false)
                } else {
                    UIView.animate(withDuration: 0.27) {
                        self.layoutCards()
                    }
                }
            })
    }

    func gestureRecognizerShouldBegin(
        _ gestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // 1.28.23: never gate here (see scroll view
        // note). False = recognizer dead for the
        // whole touch; first-sample translation is
        // too small/diagonal to judge direction.
        true
    }
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        // cardPan + scroll pan begin together;
        // axis lock in handlers decides who acts.
        gestureRecognizer === cardPan
            || other === cardPan
    }
}


// MARK: - 屏幕悬浮按钮 (1.25.0, Jonny)
//
// ZC's HomeButton ported to the plugin: one 52pt
// glass button in its own pass-through window
// (alert+1, never key), AssistiveTouch rings,
// pan to move with edge settle (edge + fraction
// persisted in the app-group defaults, shared
// host<->classic guest). Jonny 2026-12-31 纠正:
// 原来 5 秒不操作变浅 (alpha 0.35), 改成 5 秒
// 不操作消失 (alpha 0), 再次操作屏幕时出现。
// sendEvent 钩子只看触摸 phase。
//
// Actions (Jonny): tap = back to the LC desktop
// (host: minimize all guest windows; classic
// guest: leave to host), long-press = exit all
// apps (host: close every guest; classic guest:
// leave to host, ending the guest), double-tap
// reserved, no action yet. Single tap waits the
// 0.3s double-tap window, as ZC does.
//
// Switch default OFF: off = no window, no timer,
// nothing mounted. Host flip mirrors to the
// app-group suite; a classic guest reads it at
// start (flipping on while a guest already runs
// takes effect on its next launch; flipping off
// is picked up by the guest tick and unmounts).
// Multitask guests are covered by the host-side
// button (their windows live in the host).

enum LCSetGoFloatingButton {
    static let defaultsKey = "LCSetGoFloatingButton"
    private static let placementKey =
        "LCSetGoFloatingButtonPlacement"

    static var enabled: Bool {
        if let shared = LCSetGoTrafficLights.sharedDefaults(),
           shared.object(forKey: defaultsKey) != nil {
            return shared.bool(forKey: defaultsKey)
        }
        return UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var window: LCSetGoFloatingWindow?
    private static var controller:
        LCSetGoFloatingViewController?
    private static var timer: Timer?
    private static var isGuest = false
    // 1.28.14 guest->host touch wake (Darwin notify,
    // ZC's goHome/closeAllApps channel shape).
    private static let wakeName = CFNotificationName(
        "com.jonny.lcsetgo.floatingWake" as CFString)
    private static var wakeOnly = false
    private static var wakeObserverInstalled = false
    private static var lastWakePost = Date.distantPast
    private static var lastWakeLog = Date.distantPast
    private static let wakeToken = NSObject()

    static func installHost() {
        // Mirror the host switch for classic guests.
        LCSetGoTrafficLights.sharedDefaults()?.set(
            UserDefaults.standard.bool(forKey: defaultsKey),
            forKey: defaultsKey)
        guard enabled else {
            lcSetGoLog("floating button off, not mounted")
            return
        }
        start(guest: false)
    }

    static func startGuest() {
        guard enabled else {
            lcSetGoGuestLog("floating button off, not mounted")
            return
        }
        start(guest: true)
    }

    /// Multitask (LiveProcess) guest: no button of
    /// its own, only the sendEvent touch watch
    /// forwarding a throttled wake to the host,
    /// whose button is on screen but deaf to guest
    /// touches (they land in this process).
    static func startGuestWake() {
        guard enabled else {
            lcSetGoGuestLog("floating wake off, not installed")
            return
        }
        isGuest = true
        wakeOnly = true
        installTouchHook()
        lcSetGoGuestLog("floating wake hook installed (liveProcess)")
    }

    private static func installWakeObserver() {
        guard !wakeObserverInstalled else { return }
        wakeObserverInstalled = true
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(wakeToken).toOpaque(),
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    LCSetGoFloatingButton.noteGuestWake()
                }
            },
            wakeName.rawValue, nil, .deliverImmediately)
        log("floating wake observer installed")
    }

    private static func noteGuestWake() {
        guard enabled, !hiddenForSwitcher,
              let controller, window != nil
        else { return }
        if Date().timeIntervalSince(lastWakeLog) > 5 {
            lastWakeLog = Date()
            log("floating wake from guest touch")
        }
        controller.showForScreenTouch()
        controller.scheduleHideAfterIdle()
    }

    /// 1.28.32 (Jonny): no floating button over
    /// the app switcher deck. Host only: guest
    /// processes have no window here (wakeOnly)
    /// and their logic is untouched. tick and
    /// the touch/wake show paths all respect
    /// the flag, so nothing resurrects it while
    /// the deck is up.
    private static var hiddenForSwitcher = false
    static func setHiddenForSwitcher(_ hidden: Bool) {
        guard !isGuest else { return }
        hiddenForSwitcher = hidden
        if hidden {
            window?.isHidden = true
        } else if enabled, window != nil {
            window?.isHidden = false
            controller?.showForScreenTouch()
            controller?.scheduleHideAfterIdle()
        }
        log("floating button hiddenForSwitcher=\(hidden)")
    }

    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        LCSetGoTrafficLights.sharedDefaults()?.set(
            on, forKey: defaultsKey)
        lcSetGoLog("floating button switch=\(on)")
        if on {
            start(guest: false)
        } else {
            teardown()
        }
    }

    private static func start(guest: Bool) {
        isGuest = guest
        installTouchHook()
        if !guest { installWakeObserver() }
        guard window == nil else {
            window?.isHidden = false
            controller?.showButton()
            return
        }
        guard let scene = mainScene() else {
            log("floating button: no scene, retry on tick")
            startTimer()
            return
        }
        let vc = LCSetGoFloatingViewController()
        vc.onTap = {
            if isGuest {
                LCSetGoGuestLights.leaveToHost()
            } else {
                LCSetGoTrafficLights.goHome()
            }
        }
        vc.onLongPress = {
            if isGuest {
                log("floating button long press: exit guest")
                LCSetGoGuestLights.leaveToHost()
            } else {
                LCSetGoTrafficLights.closeAllApps()
            }
        }
        vc.onDoubleTap = {
            if isGuest {
                log("floating button double tap guest reserved")
            } else if !LCSetGoNewUI.presentSwitcher(source: "floatingButton") {
                log("floating button double tap switcher unavailable, goHome fallback")
                LCSetGoTrafficLights.goHome()
            }
        }
        let win = LCSetGoFloatingWindow(windowScene: scene)
        win.setValue(2001, forKey: "windowLevel") // .alert + 1, via KVC: UIWindowLevel arithmetic pulls Swift-overlay symbols outside the verified tbd set
        win.backgroundColor = .clear
        win.rootViewController = vc
        win.isHidden = false
        controller = vc
        window = win
        startTimer()
        log("floating button mounted guest=\(guest)")
    }

    private static func teardown() {
        timer?.invalidate()
        timer = nil
        window?.isHidden = true
        window = nil
        controller = nil
        log("floating button unmounted")
    }

    private static var touchHookInstalled = false
    private static var originalSendEventIMP: IMP?

    /// Screen-touch watch (Jonny): operating the
    /// screen shows the button; 5s without operation
    /// it disappears. Fail closed: no method, no
    /// hook, button simply stays visible.
    private static func installTouchHook() {
        guard !touchHookInstalled else { return }
        let sel = Selector(("sendEvent:"))
        guard let method = class_getInstanceMethod(
            UIApplication.self, sel) else {
            log("floating button touch hook skipped: no sendEvent")
            return
        }
        originalSendEventIMP = method_getImplementation(method)
        let block: @convention(block) (UIApplication, UIEvent) -> Void = { app, event in
            if let imp = LCSetGoFloatingButton.originalSendEventIMP {
                typealias Fn = @convention(c) (UIApplication, Selector, UIEvent) -> Void
                unsafeBitCast(imp, to: Fn.self)(app, sel, event)
            }
            LCSetGoFloatingButton.noteScreenEvent(event)
        }
        method_setImplementation(
            method, imp_implementationWithBlock(block))
        touchHookInstalled = true
        log("floating button touch hook installed")
    }

    private static func noteScreenEvent(_ event: UIEvent) {
        guard enabled, event.type == .touches,
              let touches = event.allTouches,
              touches.contains(where: {
                  $0.phase == .began
              }) else { return }
        if wakeOnly {
            // Guest process: forward the wake to the
            // host button, throttled (ZC watches
            // began only, in the guest).
            guard Date().timeIntervalSince(lastWakePost)
                    > 0.5 else { return }
            lastWakePost = Date()
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                wakeName, nil, nil, true)
            return
        }
        guard !hiddenForSwitcher,
              let controller, let window else { return }
        // Touches on the button itself don't count.
        guard touches.contains(where: {
            $0.phase == .began && $0.window !== window
        }) else { return }
        // ZC showButton: brighten + restart the 5s
        // countdown from the touch.
        controller.showForScreenTouch()
        controller.scheduleHideAfterIdle()
    }

    private static func startTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(
            withTimeInterval: 0.7, repeats: true) { _ in
            tick()
        }
    }

    private static func tick() {
        guard enabled else {
            teardown()
            return
        }
        if window == nil {
            start(guest: isGuest)
            return
        }
        if window?.windowScene == nil,
           let scene = mainScene() {
            window?.windowScene = scene
        }
        window?.isHidden = hiddenForSwitcher
    }

    private static func mainScene() -> UIWindowScene? {
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene,
                  ws.session.role == .windowApplication
            else { continue }
            return ws
        }
        return UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first
    }

    private static func log(_ message: String) {
        if isGuest {
            lcSetGoGuestLog(message)
        } else {
            lcSetGoLog(message)
        }
    }

    // Placement: edge 0 left / 1 right / 2 top /
    // 3 bottom + fraction along it (ZC's model,
    // own key so ZC's button keeps its own place).
    static func savedPlacement() -> (edge: Int, fraction: CGFloat) {
        let dict = LCSetGoTrafficLights.sharedDefaults()?
            .dictionary(forKey: placementKey)
            ?? UserDefaults.standard.dictionary(
                forKey: placementKey)
        guard let edge = dict?["edge"] as? NSNumber,
              let fraction = dict?["fraction"] as? NSNumber,
              (0...3).contains(edge.intValue) else {
            return (1, 0.62)
        }
        return (edge.intValue,
                min(max(CGFloat(fraction.doubleValue), 0), 1))
    }

    static func savePlacement(edge: Int, fraction: CGFloat) {
        let dict: [String: Any] = [
            "edge": edge, "fraction": Double(fraction),
        ]
        LCSetGoTrafficLights.sharedDefaults()?.set(
            dict, forKey: placementKey)
        UserDefaults.standard.set(dict, forKey: placementKey)
    }
}

/// Pass-through window: touches missing the button
/// go to the windows below (ZC verbatim).
final class LCSetGoFloatingWindow: UIWindow {
    override func hitTest(
        _ point: CGPoint, with event: UIEvent?
    ) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if hit == self || hit == rootViewController?.view {
            return nil
        }
        return hit
    }

    override var canBecomeKey: Bool { false }
}

final class LCSetGoFloatingViewController: UIViewController {
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)?
    var onDoubleTap: (() -> Void)?

    private let button = LCSetGoFloatingButtonView()
    private var pendingTap: DispatchWorkItem?
    private var isDragging = false
    private var suppressNextTap = false
    private var dragOffset = CGPoint.zero
    private var idleGeneration: UInt = 0
    private var hiddenForTouch = false
    private var edge = 1
    private var fraction: CGFloat = 0.62

    private static let edgeMargin: CGFloat = 6
    private static let idleShowDelay: TimeInterval = 5
    private static let idleAlpha: CGFloat = 0
    private static let flingCarry: CGFloat = 0.12

    override func loadView() {
        let view = UIView()
        view.backgroundColor = .clear
        self.view = view
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        reloadPlacement()
        button.addTarget(
            self, action: #selector(touchedDown),
            for: .touchDown)
        button.addTarget(
            self, action: #selector(pressed),
            for: .touchUpInside)
        button.addTarget(
            self, action: #selector(letGo),
            for: [.touchUpOutside, .touchCancel])
        button.addGestureRecognizer(UIPanGestureRecognizer(
            target: self, action: #selector(dragged(_:))))
        let longPress = UILongPressGestureRecognizer(
            target: self, action: #selector(longPressed(_:)))
        longPress.minimumPressDuration = 0.5
        button.addGestureRecognizer(longPress)
        view.addSubview(button)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        reloadPlacement()
        view.setNeedsLayout()
        showNow()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !isDragging {
            button.center = restingCenter(in: restingArea)
        }
    }

    private var restingArea: CGRect {
        let inset = LCSetGoFloatingButtonView.diameter / 2
            + Self.edgeMargin
        let safe = view.safeAreaInsets
        let size = view.bounds.size
        let top = safe.top + inset
        let bottom = size.height - safe.bottom - inset
        let area = CGRect(
            x: inset, y: top,
            width: max(size.width - inset * 2, 0),
            height: max(bottom - top, 0))
        if area.isNull || area.isEmpty {
            return CGRect(
                x: view.bounds.midX, y: view.bounds.midY,
                width: 0, height: 0)
        }
        return area
    }

    private func reloadPlacement() {
        let saved = LCSetGoFloatingButton.savedPlacement()
        edge = saved.edge
        fraction = saved.fraction
    }

    private func restingCenter(in area: CGRect) -> CGPoint {
        let x = area.minX + area.width * fraction
        let y = area.minY + area.height * fraction
        switch edge {
        case 0: return CGPoint(x: area.minX, y: y)
        case 2: return CGPoint(x: x, y: area.minY)
        case 3: return CGPoint(x: x, y: area.maxY)
        default: return CGPoint(x: area.maxX, y: y)
        }
    }

    private func settle(near point: CGPoint, in area: CGRect) {
        let x = min(max(point.x, area.minX), area.maxX)
        let y = min(max(point.y, area.minY), area.maxY)
        let alongSide = area.height > 0
            ? (y - area.minY) / area.height : 0.5
        let alongTop = area.width > 0
            ? (x - area.minX) / area.width : 0.5
        let toLeft = x - area.minX
        let toRight = area.maxX - x
        // Sides win over top/bottom unless much
        // closer (ZC side preference 3).
        let toTop = (y - area.minY) * 3
        let toBottom = (area.maxY - y) * 3
        let nearest = min(
            min(toLeft, toRight), min(toTop, toBottom))
        if nearest == toLeft {
            edge = 0; fraction = alongSide
        } else if nearest == toRight {
            edge = 1; fraction = alongSide
        } else if nearest == toTop {
            edge = 2; fraction = alongTop
        } else {
            edge = 3; fraction = alongTop
        }
        LCSetGoFloatingButton.savePlacement(
            edge: edge, fraction: fraction)
    }

    @objc private func touchedDown() { brighten() }
    @objc private func letGo() { scheduleHideAfterIdle() }

    @objc private func longPressed(
        _ recognizer: UILongPressGestureRecognizer
    ) {
        guard recognizer.state == .began else { return }
        pendingTap?.cancel()
        pendingTap = nil
        suppressNextTap = true
        UIImpactFeedbackGenerator(style: .medium)
            .impactOccurred()
        scheduleHideAfterIdle()
        onLongPress?()
    }

    @objc private func pressed() {
        if suppressNextTap {
            suppressNextTap = false
            scheduleHideAfterIdle()
            return
        }
        scheduleHideAfterIdle()
        UIImpactFeedbackGenerator(style: .light)
            .impactOccurred()
        if let pending = pendingTap {
            pending.cancel()
            pendingTap = nil
            onDoubleTap?()
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.pendingTap = nil
            self?.onTap?()
        }
        pendingTap = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.3, execute: work)
    }

    @objc private func dragged(_ pan: UIPanGestureRecognizer) {
        let finger = pan.location(in: view)
        switch pan.state {
        case .began:
            isDragging = true
            dragOffset = CGPoint(
                x: button.center.x - finger.x,
                y: button.center.y - finger.y)
            brighten()
        case .changed:
            let radius = LCSetGoFloatingButtonView.diameter / 2
            let bounds = view.bounds.insetBy(
                dx: radius, dy: radius)
            button.center = CGPoint(
                x: min(max(finger.x + dragOffset.x,
                           bounds.minX), bounds.maxX),
                y: min(max(finger.y + dragOffset.y,
                           bounds.minY), bounds.maxY))
        case .ended, .cancelled, .failed:
            isDragging = false
            suppressNextTap = true
            let velocity = pan.velocity(in: view)
            let heading = CGPoint(
                x: button.center.x + velocity.x * Self.flingCarry,
                y: button.center.y + velocity.y * Self.flingCarry)
            let area = restingArea
            settle(near: heading, in: area)
            let target = restingCenter(in: area)
            UIView.animate(
                withDuration: 0.45, delay: 0,
                usingSpringWithDamping: 0.78,
                initialSpringVelocity: 0,
                options: [.beginFromCurrentState,
                          .allowUserInteraction]) {
                self.button.center = target
            }
            scheduleHideAfterIdle()
        default:
            break
        }
    }

    private func brighten() {
        idleGeneration += 1
        hiddenForTouch = false
        UIView.animate(
            withDuration: 0.15, delay: 0,
            options: [.beginFromCurrentState,
                      .allowUserInteraction]) {
            self.button.alpha = 1
        }
    }

    /// Operating the screen again: show at once.
    func showForScreenTouch() {
        idleGeneration += 1
        hiddenForTouch = false
        UIView.animate(
            withDuration: 0.2, delay: 0,
            options: [.beginFromCurrentState,
                      .allowUserInteraction]) {
            self.button.alpha = 1
        }
    }

    /// 5s without operation: disappear (alpha 0,
    /// was dim to 0.35 before Jonny's correction).
    func scheduleHideAfterIdle() {
        idleGeneration += 1
        let generation = idleGeneration
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Self.idleShowDelay) { [weak self] in
            guard let self,
                  idleGeneration == generation,
                  !isDragging, !button.isTracking
            else { return }
            hiddenForTouch = true
            UIView.animate(
                withDuration: 0.3, delay: 0,
                options: [.beginFromCurrentState,
                          .allowUserInteraction]) {
                self.button.alpha = Self.idleAlpha
            }
        }
    }

    private func showNow() {
        button.alpha = 1
        hiddenForTouch = false
        scheduleHideAfterIdle()
    }

    func showButton() {
        reloadPlacement()
        view.setNeedsLayout()
        button.isHidden = false
        showNow()
    }

    // Leave status bar / orientations to the app
    // below (ZC verbatim approach).
    private var appViewController: UIViewController? {
        guard let ownWindow = viewIfLoaded?.window
        else { return nil }
        var appWindow: UIWindow?
        for window in ownWindow.windowScene?.windows ?? [] {
            if window == ownWindow || window.isHidden
                || window.rootViewController == nil {
                continue
            }
            if window.isKeyWindow {
                appWindow = window
                break
            }
            if appWindow == nil
                && window.windowLevel.rawValue <= 0 {
                appWindow = window
            }
        }
        var controller = appWindow?.rootViewController
        while let presented = controller?.presentedViewController,
              !presented.isBeingDismissed {
            controller = presented
        }
        return controller == self ? nil : controller
    }

    override var supportedInterfaceOrientations:
        UIInterfaceOrientationMask {
        appViewController?.supportedInterfaceOrientations ?? .all
    }

    override var childForStatusBarStyle: UIViewController? {
        appViewController
    }
    override var childForStatusBarHidden: UIViewController? {
        appViewController
    }
    override var childForHomeIndicatorAutoHidden:
        UIViewController? {
        appViewController
    }
    override var childForScreenEdgesDeferringSystemGestures:
        UIViewController? {
        appViewController
    }
}

/// The button's face (ZC verbatim parameters):
/// dark glass, AssistiveTouch rings 40/32/24 at
/// 0.12/0.22/0.92 white, 0.32 tint, 0.22 rim,
/// 0.9 pressed scale, 52pt diameter.
final class LCSetGoFloatingButtonView: UIControl {
    static let diameter: CGFloat = 52

    private let face = UIView()
    private static let rings: [(size: CGFloat, alpha: CGFloat)] =
        [(40, 0.12), (32, 0.22), (24, 0.92)]
    private static let tintAlpha: CGFloat = 0.32
    private static let rimAlpha: CGFloat = 0.22
    private static let pressedScale: CGFloat = 0.9

    override init(frame: CGRect) {
        super.init(frame: CGRect(
            x: frame.origin.x, y: frame.origin.y,
            width: Self.diameter, height: Self.diameter))
        face.frame = bounds
        face.isUserInteractionEnabled = false
        addSubview(face)
        addGlass()
        addRings()
        isAccessibilityElement = true
        accessibilityLabel = "屏幕悬浮按钮"
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func addGlass() {
        var effect: UIVisualEffect?
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.tintColor = UIColor(
                white: 0, alpha: Self.tintAlpha)
            effect = glass
        }
        let glassView = UIVisualEffectView(effect: effect)
        glassView.frame = face.bounds
        glassView.isUserInteractionEnabled = false
        if effect != nil {
            if #available(iOS 26.0, *) {
                glassView.cornerConfiguration = .capsule()
            }
        } else {
            glassView.effect = UIBlurEffect(
                style: .systemThinMaterialDark)
            glassView.layer.cornerRadius = Self.diameter / 2
            glassView.clipsToBounds = true
            glassView.layer.borderWidth = 1
            glassView.layer.borderColor = UIColor(
                white: 1, alpha: Self.rimAlpha).cgColor
            let tint = UIView(
                frame: glassView.contentView.bounds)
            tint.autoresizingMask =
                [.flexibleWidth, .flexibleHeight]
            tint.backgroundColor = UIColor(
                white: 0, alpha: Self.tintAlpha)
            glassView.contentView.addSubview(tint)
            face.layer.shadowColor = UIColor.black.cgColor
            face.layer.shadowOpacity = 0.2
            face.layer.shadowRadius = 8
            face.layer.shadowOffset = CGSize(width: 0, height: 2)
            face.layer.shadowPath =
                UIBezierPath(ovalIn: face.bounds).cgPath
        }
        face.addSubview(glassView)
    }

    private func addRings() {
        let middle = CGPoint(
            x: Self.diameter / 2, y: Self.diameter / 2)
        for ring in Self.rings {
            let view = UIView(frame: CGRect(
                x: 0, y: 0,
                width: ring.size, height: ring.size))
            view.center = middle
            view.backgroundColor = UIColor(
                white: 1, alpha: ring.alpha)
            view.layer.cornerRadius = ring.size / 2
            view.isUserInteractionEnabled = false
            face.addSubview(view)
        }
    }

    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            let scale = isHighlighted ? Self.pressedScale : 1
            UIView.animate(
                withDuration: 0.15, delay: 0,
                options: [.beginFromCurrentState,
                          .allowUserInteraction]) {
                self.face.transform = CGAffineTransform(
                    scaleX: scale, y: scale)
            }
        }
    }
}


// MARK: - Panel: version + settings + online update
//
// 1.5.0 (Jonny): one update button right of the version
// line carries every state (检查更新 / 检查中… / 已是最新 /
// 更新到 x.x.x / 更新中… / 失败重试); update notes live
// in the restart alert, not the panel; the bottom big
// button and status rows are gone.


// MARK: - Panel custom presentation (续10)
//
// pageSheet on iOS 26 floats inset from edges and
// its white container kept showing right/bottom
// despite edge-attach/unclip patches (续7-续9).
// Own the frame instead: full container width,
// bottom flush, top corners masked on presented
// view, dimming + grabber + drag between
// medium/large heights, swipe-down dismiss.

final class LCSetGoPanelTransitioning: NSObject,
    UIViewControllerTransitioningDelegate {
    static let shared = LCSetGoPanelTransitioning()
    func presentationController(
        forPresented presented: UIViewController,
        presenting: UIViewController?,
        source: UIViewController
    ) -> UIPresentationController? {
        LCSetGoPanelPresentationController(
            presentedViewController: presented,
            presenting: presenting)
    }
    func animationController(
        forPresented presented: UIViewController,
        presenting: UIViewController,
        source: UIViewController
    ) -> UIViewControllerAnimatedTransitioning? {
        LCSetGoPanelAnimator(presenting: true)
    }
    func animationController(
        forDismissed dismissed: UIViewController
    ) -> UIViewControllerAnimatedTransitioning? {
        LCSetGoPanelAnimator(presenting: false)
    }
}

final class LCSetGoPanelAnimator: NSObject,
    UIViewControllerAnimatedTransitioning {
    private let presenting: Bool
    init(presenting: Bool) { self.presenting = presenting }
    func transitionDuration(
        using context: UIViewControllerContextTransitioning?
    ) -> TimeInterval { 0.35 }
    func animateTransition(
        using context: UIViewControllerContextTransitioning
    ) {
        let container = context.containerView
        if presenting {
            guard let toView = context.view(forKey: .to)
            else { context.completeTransition(false); return }
            let final = context.finalFrame(
                for: context.viewController(forKey: .to)!)
            // 续13 (Jonny): slide up only, no
            // left-to-right expand. Lock final
            // width/height before animating and
            // lay out at final size first, so
            // content/background never grow
            // horizontally during presentation.
            UIView.performWithoutAnimation {
                toView.frame = final.offsetBy(
                    dx: 0, dy: container.bounds.height)
                toView.bounds.size = final.size
                container.addSubview(toView)
                toView.layoutIfNeeded()
                toView.layer.removeAllAnimations()
            }
            UIView.animate(
                withDuration: transitionDuration(using: context),
                delay: 0,
                options: [.curveEaseOut],
                animations: {
                    toView.frame = CGRect(
                        x: final.origin.x,
                        y: final.origin.y,
                        width: final.width,
                        height: final.height)
                    toView.layoutIfNeeded()
                },
                completion: {
                    context.completeTransition(!$0 ? false
                        : !context.transitionWasCancelled)
                })
        } else {
            guard let fromView = context.view(forKey: .from)
            else { context.completeTransition(false); return }
            UIView.animate(
                withDuration: transitionDuration(using: context),
                delay: 0,
                options: [.curveEaseIn],
                animations: {
                    fromView.frame = fromView.frame.offsetBy(
                        dx: 0, dy: container.bounds.height)
                },
                completion: { _ in
                    context.completeTransition(
                        !context.transitionWasCancelled)
                })
        }
    }
}

final class LCSetGoPanelPresentationController:
    UIPresentationController, UIGestureRecognizerDelegate {
    private let dimming = UIView()
    private let grabber = UIView()
    private var heightOverride: CGFloat?
    private var large = false
    private var panning = false
    private var panStartHeight: CGFloat = 0

    private func mediumHeight(_ h: CGFloat) -> CGFloat {
        max(480, h * 0.62)
    }
    private func largeHeight(_ h: CGFloat) -> CGFloat {
        h - (containerView?.safeAreaInsets.top ?? 47) - 8
    }
    override var frameOfPresentedViewInContainerView: CGRect {
        guard let c = containerView else { return .zero }
        let h = heightOverride
            ?? (large ? largeHeight(c.bounds.height)
                      : mediumHeight(c.bounds.height))
        return CGRect(x: 0, y: c.bounds.height - h,
                      width: c.bounds.width, height: h)
    }
    override func presentationTransitionWillBegin() {
        guard let c = containerView,
              let presented = presentedView else { return }
        dimming.frame = c.bounds
        dimming.backgroundColor = UIColor.black
            .withAlphaComponent(0.35)
        dimming.alpha = 0
        dimming.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dimming.addGestureRecognizer(UITapGestureRecognizer(
            target: self, action: #selector(dimmingTapped)))
        c.insertSubview(dimming, at: 0)
        presented.layer.cornerRadius = 38
        presented.layer.maskedCorners =
            [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        presented.clipsToBounds = true
        // 续14 (Jonny): presented bg must NOT be
        // white — ultraThin blur samples backdrop
        // past the wallpaper's bottom edge and
        // washes the bottom strip white. Clear:
        // backdrop there is dimming + mirrored
        // wallpaper extension, never white.
        presented.backgroundColor = .clear
        grabber.backgroundColor = UIColor.label
            .withAlphaComponent(0.3)
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        presented.addSubview(grabber)
        NSLayoutConstraint.activate([
            grabber.topAnchor.constraint(
                equalTo: presented.topAnchor, constant: 8),
            grabber.centerXAnchor.constraint(
                equalTo: presented.centerXAnchor),
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
        ])
        let pan = UIPanGestureRecognizer(
            target: self, action: #selector(panned(_:)))
        pan.delegate = self
        presented.addGestureRecognizer(pan)
        presentedViewController.transitionCoordinator?
            .animate(alongsideTransition: { _ in
                self.dimming.alpha = 1
            })
    }
    override func dismissalTransitionWillBegin() {
        presentedViewController.transitionCoordinator?
            .animate(alongsideTransition: { _ in
                self.dimming.alpha = 0
            })
    }
    override func containerViewWillLayoutSubviews() {
        super.containerViewWillLayoutSubviews()
        dimming.frame = containerView?.bounds ?? .zero
        // 续13: during present/dismiss the
        // animator owns the frame (vertical
        // slide only); resetting here mid-
        // transition caused horizontal expand.
        if !panning,
           presentedViewController
               .transitionCoordinator == nil {
            presentedView?.frame =
                frameOfPresentedViewInContainerView
        }
    }
    @objc private func dimmingTapped() {
        presentedViewController.dismiss(animated: true)
    }
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        // 1.28.19 (Jonny): drag anywhere on the
        // panel, not only the grabber strip.
        // Touches starting on a control (switch/
        // button) stay with the control so flips
        // and taps still work.
        var v = touch.view
        while let cur = v, cur !== presentedView {
            if cur is UIControl { return false }
            v = cur.superview
        }
        return true
    }
    func gestureRecognizerShouldBegin(
        _ gestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // Only vertical drags move the panel;
        // horizontal movement is not ours.
        guard let pan = gestureRecognizer
                as? UIPanGestureRecognizer,
              let c = containerView else { return true }
        let v = pan.velocity(in: c)
        return abs(v.y) >= abs(v.x)
    }
    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard let c = containerView,
              let presented = presentedView else { return }
        let total = c.bounds.height
        switch pan.state {
        case .began:
            panning = true
            panStartHeight = presented.frame.height
            // 续16: matte only, no effect swap
            // during drag (switching flashed).
        case .changed:
            let h = min(largeHeight(total),
                        max(240, panStartHeight
                            - pan.translation(in: c).y))
            heightOverride = h
            presented.frame = CGRect(
                x: 0, y: total - h,
                width: c.bounds.width, height: h)
            // 续11: force layout so background
            // layers stretch with height now,
            // not next runloop (bottom white).
            presented.layoutIfNeeded()
        case .ended, .cancelled:
            panning = false
            let velocity = pan.velocity(in: c).y
            let h = presented.frame.height
            if velocity > 900
                || h < mediumHeight(total) - 140 {
                presentedViewController.dismiss(animated: true)
                return
            }
            large = abs(h - largeHeight(total))
                < abs(h - mediumHeight(total))
            heightOverride = nil
            UIView.animate(withDuration: 0.3,
                           delay: 0,
                           options: [.curveEaseOut],
                           animations: {
                presented.frame =
                    self.frameOfPresentedViewInContainerView
                presented.layoutIfNeeded()
            })
        default:
            break
        }
    }
}


final class LCSetGoPanelViewController: UIViewController {
    private let checkButton = UIButton(type: .system)
    /// 1.25.0 续3 (Jonny): 单窗口 = 开关胶囊,
    /// 开 = 安装, 关 = 卸载 (was 安装/卸载双段胶囊).
    private let globalSwitch = UISwitch()
    private var latestVersion: String?
    private var latestNotes = ""
    private var hasUpdate = false
    private var busy = false
    /// 1.11.0: set when opened from the auto-check
    /// alert's 安装更新; installs as soon as the
    /// panel appears.
    var pendingAutoInstall: (version: String, notes: String)?
    /// 1.13.0 (Jonny): opening the panel always runs
    /// one update check, no throttle.
    private var didPanelAutoCheck = false
    /// 1.25.0 续8 (Jonny): panel wallpaper is
    /// laid out at full screen size and offset
    /// against the panel position, so it lines
    /// up with the App-page wallpaper instead of
    /// being aspectFill-squeezed into the panel.
    /// 1.27.0 续3 (Jonny): pairing state label
    /// left of the 导入配对文件 button; always
    /// shown, green 已导入 / red 未导入.
    private let pairingStateLabel = UILabel()
    /// 1.28.0 slim: payload download state
    /// under the StikJIT row.
    private let payloadStateLabel = UILabel()
    private var panelWallpaperView: UIImageView?
    private var panelWallpaperMirror: UIImageView?
    private var panelWallpaperDim: UIView?
    private var panelWallpaperLink: CADisplayLink?
    /// 续16: panel background is matte only
    /// (ultraThin frost, no glass switching —
    /// swapping effects flashed).

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshGlobalSwitch()
        refreshPairingState()
        LCSetGoStikJIT.shared.refreshPayloadState()
        refreshPayloadState()
        LCSetGoStikJIT.shared.onPayloadStateChange = {
            [weak self] in
            self?.refreshPayloadState()
        }
        // 续10: custom presentation owns frame;
        // no ancestor unclip/container clearing.
        navigationController?.view.backgroundColor = .clear
        alignPanelWallpaper()
        startPanelWallpaperLink()
    }

    /// 1.27.0 续3 (Jonny): pairing state left
    /// of the import button, always shown:
    /// green 已导入 when a pairing file exists
    /// (LCStikJIT folder or any search path),
    /// red 未导入 otherwise.
    func refreshPairingState() {
        if LCSetGoStikJIT.hasPairingFile() {
            pairingStateLabel.text = "已导入"
            pairingStateLabel.textColor = .systemGreen
        } else {
            pairingStateLabel.text = "未导入"
            pairingStateLabel.textColor = .systemRed
        }
    }

    func refreshPayloadState() {
        let state = LCSetGoStikJIT.shared.payloadState
        payloadStateLabel.text = state.label
        switch state {
        case .ready:
            payloadStateLabel.textColor = .systemGreen
        case .downloading:
            payloadStateLabel.textColor = .systemOrange
        case .failed:
            payloadStateLabel.textColor = .systemRed
        case .notDownloaded:
            payloadStateLabel.textColor = .secondaryLabel
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        panelWallpaperLink?.invalidate()
        panelWallpaperLink = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        alignPanelWallpaper()
    }

    override func traitCollectionDidChange(
        _ previousTraitCollection: UITraitCollection?
    ) {
        super.traitCollectionDidChange(
            previousTraitCollection)
        panelWallpaperDim?.alpha =
            traitCollection.userInterfaceStyle == .dark
            ? 0.25 : 0
        alignPanelWallpaper()
    }

    private func startPanelWallpaperLink() {
        guard panelWallpaperView != nil,
              panelWallpaperLink == nil else { return }
        let link = CADisplayLink(
            target: self,
            selector: #selector(panelWallpaperTick))
        // 续6: 60Hz is plenty for a background
        // offset; ProMotion 120 doubled the work.
        link.preferredFrameRateRange =
            CAFrameRateRange(minimum: 30,
                             maximum: 60,
                             preferred: 60)
        link.add(to: .main, forMode: .common)
        panelWallpaperLink = link
    }

    @objc private func panelWallpaperTick() {
        alignPanelWallpaper()
    }

    /// Wallpaper frame = full screen, origin
    /// shifted by -(panel origin on screen), so
    /// the panel reveals exactly the slice of
    /// wallpaper behind it. Presentation layer
    /// keeps it glued during sheet drag and
    /// present/dismiss animation.
    private func alignPanelWallpaper() {
        guard let wallpaperView = panelWallpaperView,
              let window = view.window else { return }
        let screenSize = window.windowScene?.screen
            .bounds.size ?? window.bounds.size
        guard screenSize.width > 0,
              screenSize.height > 0 else { return }
        let originInWindow: CGPoint
        if let presented = view.layer.presentation(),
           let windowPresented = window.layer
            .presentation() {
            originInWindow = presented.convert(
                .zero, to: windowPresented)
        } else {
            originInWindow = view.convert(.zero, to: nil)
        }
        // 续7: frame writes (续5 known-good);
        // skip sub-half-point jitter only.
        // 续9: clip extends -80 leading, so
        // wallpaper x shifts +80 in clip coords.
        let target = CGRect(
            x: 80 - (window.frame.origin.x
                + originInWindow.x),
            y: -(window.frame.origin.y
                + originInWindow.y),
            width: screenSize.width,
            height: screenSize.height)
        let current = wallpaperView.frame
        if abs(current.origin.x - target.origin.x) > 0.5
            || abs(current.origin.y - target.origin.y) > 0.5
            || current.size != target.size {
            wallpaperView.frame = target
        }
        // 续14: mirrored copy below the wallpaper
        // bottom edge, so blur sampling past the
        // panel bottom sees wallpaper, not white.
        if let mirror = panelWallpaperMirror {
            let center = CGPoint(
                x: target.origin.x + target.width / 2,
                y: target.origin.y + target.height * 1.5)
            if abs(mirror.center.x - center.x) > 0.5
                || abs(mirror.center.y - center.y) > 0.5
                || mirror.bounds.size != target.size {
                mirror.bounds = CGRect(
                    origin: .zero, size: target.size)
                mirror.center = center
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let pending = pendingAutoInstall {
            pendingAutoInstall = nil
            latestVersion = pending.version
            latestNotes = pending.notes
            hasUpdate = true
            performUpdate()
        } else if !didPanelAutoCheck {
            didPanelAutoCheck = true
            checkForUpdate(installIfNewer: false)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "LCSetGo"
        // 1.25.0 续7 (Jonny 录屏): 自绘背景 —
        // 面板内壁纸图 + 玻璃 + 固定 tint, 不透
        // sheet 容器。拖动整块移动无重影, 半拉
        // 全拉同透度。无壁纸 = 系统底色。
        // 续14: no white base under the frost —
        // wallpaper (or clear over dimming) is
        // the backdrop everywhere, incl. bottom.
        view.backgroundColor = .clear
        if let docs = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask).first,
           let wallpaper = UIImage(contentsOfFile:
            docs.appending(path: "LCSetGo/wallpaper.jpg")
                .path) {
            // 1.25.0 续8 (Jonny): full-screen
            // wallpaper inside a panel-sized clip
            // container; alignPanelWallpaper()
            // offsets it against the panel so it
            // matches the App-page wallpaper
            // position/scale (no squeeze).
            let clip = UIView()
            clip.clipsToBounds = true
            // 续7 通底: background extends +90
            // below panel bottom (square, sheet
            // provides top rounding); no ancestor
            // unclip (续6 doubling regression).
            clip.isUserInteractionEnabled = false
            clip.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(clip)
            NSLayoutConstraint.activate([
                clip.topAnchor.constraint(
                    equalTo: view.topAnchor),
                clip.bottomAnchor.constraint(
                    equalTo: view.bottomAnchor,
                    constant: 600),
                clip.leadingAnchor.constraint(
                    equalTo: view.leadingAnchor,
                    constant: -80),
                clip.trailingAnchor.constraint(
                    equalTo: view.trailingAnchor,
                    constant: 80),
            ])
            let wallpaperView = UIImageView(
                image: wallpaper)
            wallpaperView.contentMode = .scaleAspectFill
            wallpaperView.clipsToBounds = true
            wallpaperView.frame = view.bounds
            clip.addSubview(wallpaperView)
            panelWallpaperView = wallpaperView
            let mirror = UIImageView(image: wallpaper)
            mirror.contentMode = .scaleAspectFill
            mirror.clipsToBounds = true
            mirror.transform = CGAffineTransform(
                scaleX: 1, y: -1)
            clip.addSubview(mirror)
            panelWallpaperMirror = mirror
            let dim = UIView()
            dim.backgroundColor = .black
            dim.alpha = traitCollection
                .userInterfaceStyle == .dark ? 0.25 : 0
            dim.isUserInteractionEnabled = false
            dim.translatesAutoresizingMaskIntoConstraints = false
            clip.addSubview(dim)
            NSLayoutConstraint.activate([
                dim.topAnchor.constraint(
                    equalTo: clip.topAnchor),
                dim.bottomAnchor.constraint(
                    equalTo: clip.bottomAnchor),
                dim.leadingAnchor.constraint(
                    equalTo: clip.leadingAnchor),
                dim.trailingAnchor.constraint(
                    equalTo: clip.trailingAnchor),
            ])
            panelWallpaperDim = dim
        }
        // 续16 (Jonny): glass/matte switching
        // flashed; matte only, even more
        // transparent than 续14. Clear backing
        // + mirrored wallpaper (续14) retained,
        // so no white wash at the bottom.
        let panelEffect = UIBlurEffect(
            style: .systemUltraThinMaterial)
        if let bar = navigationController?.navigationBar {
            let appearance = UINavigationBarAppearance()
            appearance.configureWithTransparentBackground()
            bar.standardAppearance = appearance
            bar.scrollEdgeAppearance = appearance
        }
        // 续12: frosted blur always on (wallpaper
        // or not); extends past right/bottom so
        // drag-up never exposes white.
        let panelFrost = UIVisualEffectView(
            effect: panelEffect)
        panelFrost.alpha = 0.70 // variant C
        panelFrost.translatesAutoresizingMaskIntoConstraints = false
        panelFrost.clipsToBounds = true
        panelFrost.isUserInteractionEnabled = false
        view.addSubview(panelFrost)
        NSLayoutConstraint.activate([
            panelFrost.topAnchor.constraint(
                equalTo: view.topAnchor),
            panelFrost.bottomAnchor.constraint(
                equalTo: view.bottomAnchor,
                constant: 600),
            panelFrost.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: -80),
            panelFrost.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: 80),
        ])
        let fixedTint = UIView()
        fixedTint.clipsToBounds = true
        fixedTint.backgroundColor = UIColor
            .systemBackground.withAlphaComponent(
                panelWallpaperView == nil ? 0 : 0)
        fixedTint.isUserInteractionEnabled = false
        fixedTint.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(fixedTint)
        NSLayoutConstraint.activate([
            fixedTint.topAnchor.constraint(
                equalTo: view.topAnchor),
            fixedTint.bottomAnchor.constraint(
                equalTo: view.bottomAnchor,
                constant: 600),
            fixedTint.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: -80),
            fixedTint.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: 80),
        ])
        navigationItem.rightBarButtonItem
 = UIBarButtonItem(
            systemItem: .done, primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            })

        let versionDetail = UILabel()
        versionDetail.text = "版本 \(LCSetGoInfo.version)（\(LCSetGoInfo.buildDate)）\nLiveContainer 设置插件"
        versionDetail.font = .systemFont(ofSize: 15)
        // 1.25.0 续9 (Jonny): 主色与开关标题一致,
        // 不要次级灰少一个色号 (深浅同)。
        versionDetail.textColor = .label
        versionDetail.numberOfLines = 0
        versionDetail.setContentHuggingPriority(.defaultLow, for: .horizontal)

        var checkConfig = UIButton.Configuration.filled()
        checkConfig.title = "检查更新"
        checkConfig.cornerStyle = .capsule
        checkConfig.buttonSize = .small
        checkConfig.contentInsets = NSDirectionalEdgeInsets(
            top: 6, leading: 14, bottom: 6, trailing: 14)
        checkButton.configuration = checkConfig
        checkButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        checkButton.setContentHuggingPriority(.required, for: .horizontal)
        checkButton.setContentCompressionResistancePriority(
            .required, for: .horizontal)
        checkButton.addAction(UIAction { [weak self] _ in
            self?.updateButtonTapped()
        }, for: .primaryActionTriggered)

        let versionRow = UIStackView(
            arrangedSubviews: [versionDetail, checkButton])
        versionRow.axis = .horizontal
        versionRow.alignment = .center
        versionRow.spacing = 12

        // 1.13.0 (Jonny): four options, two-column
        // grid of rounded cards, name on top and the
        // control below; no note lines from now on.
        // Order: 隐藏窗口栏 / 隐藏快捷栏 /
        // 窗口控制按钮 / 窗口控制按钮（单窗口）.
        // 1.15.1 (Jonny): cards smaller — tighter
        // padding/spacing, one-line titles, and a
        // line-style SF Symbol before each title
        // (D 极简细线风, no filled tile).
        func makeCard(title: String, symbol: String,
                      control: UIView) -> UIView {
            // 1.25.0 续4 (Jonny): 无框行 — 不要开关
            // 后面那层圆角边框卡片 (C 版示例);
            // 图标+标题+开关直接在面板玻璃上,
            // 无卡片底/边框/圆角。
            let card = UIView()
            let icon = UIImageView(image: UIImage(
                systemName: symbol,
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 15, weight: .regular)))
            icon.tintColor = UIColor.label.withAlphaComponent(0.85)
            icon.contentMode = .center
            icon.setContentHuggingPriority(.required, for: .horizontal)
            icon.setContentCompressionResistancePriority(
                .required, for: .horizontal)
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 20),
                icon.heightAnchor.constraint(equalToConstant: 18),
            ])
            let label = UILabel()
            label.text = title
            label.font = .systemFont(ofSize: 14)
            label.numberOfLines = 1
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.7
            label.setContentCompressionResistancePriority(
                .defaultLow, for: .horizontal)
            // 1.25.0 续2 (Jonny) 布局 C: one compact
            // row — icon + title left, control right
            // on the same line (was title over
            // control, which stretched every card).
            control.setContentHuggingPriority(
                .required, for: .horizontal)
            control.setContentCompressionResistancePriority(
                .required, for: .horizontal)
            let inner = UIStackView(
                arrangedSubviews: [icon, label, control])
            inner.axis = .horizontal
            inner.alignment = .center
            inner.spacing = 5
            inner.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(inner)
            NSLayoutConstraint.activate([
                inner.topAnchor.constraint(
                    equalTo: card.topAnchor, constant: 7),
                inner.leadingAnchor.constraint(
                    equalTo: card.leadingAnchor, constant: 2),
                inner.trailingAnchor.constraint(
                    equalTo: card.trailingAnchor,
                    constant: -2),
                inner.bottomAnchor.constraint(
                    equalTo: card.bottomAnchor, constant: -7),
            ])
            return card
        }

        // 1.1.0 first setting: 隐藏窗口栏. State lives
        // in standard defaults under vaeann's key;
        // flipping it re-runs the host layout on
        // every open guest window.
        let hideBarSwitch = UISwitch()
        hideBarSwitch.isOn = LCSetGoWindowBar.hideEnabled
        hideBarSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoWindowBar.defaultsKey)
            lcSetGoLog("hide window bar switch=\(toggle.isOn)")
            LCSetGoWindowBar.refreshOpenWindows()
        }, for: .valueChanged)

        // 1.10.0: 隐藏快捷栏 own switch (Jonny
        // reopened it); 1.11.0 renamed and second.
        let quickDockSwitch = UISwitch()
        quickDockSwitch.isOn = UserDefaults.standard.bool(forKey: LCSetGoQuickDock.defaultsKey)
        quickDockSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoQuickDock.defaultsKey)
            lcSetGoLog("hide quick dock switch=\(toggle.isOn)")
            LCSetGoQuickDock.switchFlipped()
        }, for: .valueChanged)

        // 1.8.0: 窗口控制按钮 own switch, third.
        let controlsSwitch = UISwitch()
        controlsSwitch.isOn = LCSetGoTrafficLights.enabled
        controlsSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoTrafficLights.defaultsKey)
            lcSetGoLog("window controls switch=\(toggle.isOn)")
            LCSetGoTrafficLights.switchFlipped()
        }, for: .valueChanged)

        // 1.17.0 (Jonny): 多任务标识 + 软件版本
        // switches for the App-grid decorations,
        // both default on; the 0.7s tick hides the
        // dots / version labels when flipped off.
        let dotSwitch = UISwitch()
        dotSwitch.isOn = LCSetGoGridDecor.dotEnabled
        dotSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoGridDecor.dotDefaultsKey)
            lcSetGoLog("running dot switch=\(toggle.isOn)")
        }, for: .valueChanged)

        let versionSwitch = UISwitch()
        versionSwitch.isOn = LCSetGoGridDecor.versionEnabled
        versionSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoGridDecor.versionDefaultsKey)
            lcSetGoLog("app version switch=\(toggle.isOn)")
        }, for: .valueChanged)

        // 1.9.0: global copy install. 1.25.0 续3
        // (Jonny): 开关胶囊, 开 = 安装 / 关 = 卸载,
        // same toggle as every other card; state
        // syncs from the real install state and a
        // failed toggle rolls back (globalCopyToggled).
        globalSwitch.isOn = LCSetGoGlobalCopy.isInstalled
        globalSwitch.addAction(UIAction { [weak self] action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            self?.globalCopyToggled(toggle)
        }, for: .valueChanged)

        func makeRow(_ left: UIView, _ right: UIView) -> UIStackView {
            let row = UIStackView(arrangedSubviews: [left, right])
            row.axis = .horizontal
            row.alignment = .fill
            row.distribution = .fillEqually
            row.spacing = 10
            return row
        }
        // 1.25.0 续2: cards assembled grouped at
        // the stack below (布局 C), not in switch
        // definition order.

        // 1.20.0 (Jonny): 修复文件导入 master
        // switch, seventh card; on = every app's
        // per-app 修复文件导入 defaults on, off
        // restores each app's original value.
        let fixImportSwitch = UISwitch()
        fixImportSwitch.isOn = LCSetGoFixFileImport.enabled
        fixImportSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoFixFileImport.switchFlipped(toggle.isOn)
        }, for: .valueChanged)
        // 1.20.0 (Jonny): 多任务模式 master
        // switch, eighth card; on = the first six
        // LC 设置-多任务 options default on, off
        // restores their original values.
        let multitaskSwitch = UISwitch()
        multitaskSwitch.isOn = LCSetGoMultitaskMode.enabled
        multitaskSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoMultitaskMode.switchFlipped(toggle.isOn)
        }, for: .valueChanged)

        // 1.21.0 (Jonny): 模块自动签名 switch,
        // ninth card, default on; launch scan
        // batch-signs invalid modules/plugins.
        let autoSignSwitch = UISwitch()
        autoSignSwitch.isOn = LCSetGoAutoSign.enabled
        autoSignSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoAutoSign.switchFlipped(toggle.isOn)
        }, for: .valueChanged)
        // 1.28.15 (Jonny): 默认覆盖安装, default
        // on; same-bundle install auto-replaces
        // the existing copy, no confirm dialog.
        let overwriteSwitch = UISwitch()
        overwriteSwitch.isOn = LCSetGoDefaultOverwrite.enabled
        overwriteSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            UserDefaults.standard.set(
                toggle.isOn,
                forKey: LCSetGoDefaultOverwrite.defaultsKey)
            lcSetGoLog("default overwrite switch=\(toggle.isOn)")
        }, for: .valueChanged)
        // 1.28.17 (Jonny): 应用保活, default off;
        // guest processes run a silent-audio loop
        // (CZFKeepAlive route) so backgrounded
        // apps are not suspended/killed.
        let keepAliveSwitch = UISwitch()
        keepAliveSwitch.isOn = LCSetGoKeepAlive.enabled
        keepAliveSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoKeepAlive.switchFlipped(toggle.isOn)
        }, for: .valueChanged)
        // 1.25.0 (Jonny): 自动图标颜色, default on.
        let autoIconSwitch = UISwitch()
        autoIconSwitch.isOn = LCSetGoGridDecor.autoIconEnabled
        autoIconSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            UserDefaults.standard.set(
                toggle.isOn,
                forKey: LCSetGoGridDecor.autoIconDefaultsKey)
            lcSetGoLog("auto icon color switch=\(toggle.isOn)")
        }, for: .valueChanged)

        // 1.25.0 (Jonny): 屏幕悬浮按钮 switch,
        // default off; ZC HomeButton ported.
        let floatingSwitch = UISwitch()
        floatingSwitch.isOn = LCSetGoFloatingButton.enabled
        floatingSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoFloatingButton.switchFlipped(toggle.isOn)
        }, for: .valueChanged)
        // 1.28.4 (Jonny): new快捷栏 / App切换器, 默认关。
        let newQuickBarSwitch = UISwitch()
        newQuickBarSwitch.isOn = UserDefaults.standard
            .bool(forKey: LCSetGoNewUI.quickBarKey)
        newQuickBarSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoNewUI.quickBarFlipped(toggle.isOn)
        }, for: .valueChanged)
        let appSwitcherSwitch = UISwitch()
        appSwitcherSwitch.isOn = UserDefaults.standard
            .bool(forKey: LCSetGoNewUI.switcherKey)
        appSwitcherSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoNewUI.switcherFlipped(toggle.isOn)
        }, for: .valueChanged)
        // 1.27.0 (Jonny): StikJIT 整行, 系统组。
        // 左开关 (默认关) + 右导入配对文件按钮。
        let stikJITSwitch = UISwitch()
        stikJITSwitch.isOn = LCSetGoStikJIT.enabled
        stikJITSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch
            else { return }
            LCSetGoStikJIT.switchFlipped(toggle.isOn)
        }, for: .valueChanged)
        var importConfig = UIButton.Configuration.filled()
        importConfig.title = "导入配对文件"
        importConfig.cornerStyle = .capsule
        importConfig.buttonSize = .small
        importConfig.contentInsets = NSDirectionalEdgeInsets(
            top: 6, leading: 14, bottom: 6, trailing: 14)
        let importPairingButton = UIButton(type: .system)
        importPairingButton.configuration = importConfig
        importPairingButton.titleLabel?.font =
            .systemFont(ofSize: 13, weight: .medium)
        importPairingButton.setContentHuggingPriority(
            .required, for: .horizontal)
        importPairingButton.setContentCompressionResistancePriority(
            .required, for: .horizontal)
        importPairingButton.addAction(UIAction { [weak self] _ in
            self?.importPairingTapped()
        }, for: .primaryActionTriggered)
        func makeStikJITRow() -> UIView {
            // 1.27.0 续2 (Jonny): 开关与其它开关
            // 同步对齐 — 左半列走 makeCard (与双列
            // 左列同宽, 开关右缘同 x), 右半列放
            // 导入按钮右对齐 (右缘同右列开关)。
            // makeRow fillEqually spacing 10, 与
            // 其它行完全一致; 行高 = makeCard 高。
            let right = UIView()
            importPairingButton.translatesAutoresizingMaskIntoConstraints = false
            right.addSubview(importPairingButton)
            // 1.27.0 续3 (Jonny): pairing state
            // label left of the button (font a
            // touch smaller than the button's
            // 13pt); button right edge aligned.
            pairingStateLabel.font =
                .systemFont(ofSize: 11, weight: .semibold)
            pairingStateLabel.setContentHuggingPriority(
                .required, for: .horizontal)
            pairingStateLabel
                .setContentCompressionResistancePriority(
                    .required, for: .horizontal)
            pairingStateLabel
                .translatesAutoresizingMaskIntoConstraints
                = false
            right.addSubview(pairingStateLabel)
            NSLayoutConstraint.activate([
                importPairingButton.trailingAnchor.constraint(
                    equalTo: right.trailingAnchor,
                    constant: -2),
                importPairingButton.centerYAnchor.constraint(
                    equalTo: right.centerYAnchor),
                pairingStateLabel.trailingAnchor.constraint(
                    equalTo: importPairingButton
                        .leadingAnchor,
                    constant: -8),
                pairingStateLabel.centerYAnchor.constraint(
                    equalTo: right.centerYAnchor),
                pairingStateLabel.leadingAnchor.constraint(
                    greaterThanOrEqualTo: right
                        .leadingAnchor),
            ])
            refreshPairingState()
            let mainRow = makeRow(
                makeCard(title: "StikJIT",
                         symbol: "bolt",
                         control: stikJITSwitch),
                right)
            payloadStateLabel.font =
                .systemFont(ofSize: 11, weight: .semibold)
            refreshPayloadState()
            let container = UIStackView(
                arrangedSubviews: [mainRow,
                                   payloadStateLabel])
            container.axis = .vertical
            container.spacing = 2
            return container
        }
        // 1.25.0 续2 (Jonny) 布局 C 修订: section
        // headers + two-column compact cards;
        // 窗口控制按钮（单窗口）full-width row
        // (long name + capsule).
        func makeSection(_ title: String) -> UILabel {
            let header = UILabel()
            header.text = title
            // 1.25.0 续9 (Jonny): 分类标题加粗 +
            // 主色与开关标题一致 (深浅同)。
            // 1.25.0 续10 (Jonny): 分类标题字号
            // 与版本行同大 (15pt), bold。
            header.font = .systemFont(
                ofSize: 15, weight: .bold)
            header.textColor = .label
            return header
        }
        let windowHeader = makeSection("窗口")
        let desktopHeader = makeSection("桌面")
        let systemHeader = makeSection("系统")
        let stack = UIStackView(arrangedSubviews: [
            versionRow,
            windowHeader,
            makeRow(
                makeCard(title: "隐藏窗口栏",
                         symbol: "rectangle.topthird.inset.filled",
                         control: hideBarSwitch),
                makeCard(title: "隐藏快捷栏",
                         symbol: "sidebar.right",
                         control: quickDockSwitch)),
            // 1.25.0 续6 (Jonny): 改名后单任务
            // 控制按钮变短, 不再整行, 回双列与
            // 多任务控制按钮配对; 多任务模式
            // 单列半宽, 右侧留空对齐。
            makeRow(
                makeCard(title: "多任务控制按钮",
                         symbol: "macwindow",
                         control: controlsSwitch),
                makeCard(title: "单任务控制按钮",
                         symbol: "rectangle",
                         control: globalSwitch)),
            // 1.28.19 (Jonny): 多任务模式右边空位
            // 填满 — new快捷栏上移补位。
            // 1.28.38 (Jonny): App切换器单独
            // makeCard 整行, 开关被顶到最右,
            // 中间空一大片; 改双列左列,
            // 右列空占位, 开关与左列对齐。
            makeRow(
                makeCard(title: "多任务模式",
                         symbol: "rectangle.3.group",
                         control: multitaskSwitch),
                makeCard(title: "new快捷栏",
                         symbol: "sidebar.right",
                         control: newQuickBarSwitch)),
            makeRow(
                makeCard(title: "App切换器",
                         symbol: "rectangle.stack",
                         control: appSwitcherSwitch),
                UIView()),
            desktopHeader,
            makeRow(
                makeCard(title: "多任务角标",
                         symbol: "circle.fill",
                         control: dotSwitch),
                makeCard(title: "软件版本",
                         symbol: "tag",
                         control: versionSwitch)),
            makeRow(
                makeCard(title: "自动图标颜色",
                         symbol: "circle.lefthalf.filled",
                         control: autoIconSwitch),
                makeCard(title: "屏幕悬浮按钮",
                         symbol: "circle.circle",
                         control: floatingSwitch)),
            systemHeader,
            makeRow(
                makeCard(title: "修复文件导入",
                         symbol: "tray.and.arrow.down",
                         control: fixImportSwitch),
                makeCard(title: "模块自动签名",
                         symbol: "signature",
                         control: autoSignSwitch)),
            makeRow(
                makeCard(title: "默认覆盖安装",
                         symbol: "square.and.arrow.down",
                         control: overwriteSwitch),
                makeCard(title: "应用保活",
                         symbol: "heart.circle",
                         control: keepAliveSwitch)),
            // 1.27.0 (Jonny): StikJIT 独占一行。
            makeStikJITRow(),
        ])
        stack.axis = .vertical
        stack.spacing = 8
        stack.setCustomSpacing(14, after: versionRow)
        for header in [windowHeader, desktopHeader,
                       systemHeader] {
            stack.setCustomSpacing(6, after: header)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    // MARK: Update check / install (SourceBox plugin route)

    /// 1.14.1 (Jonny: 面板 1.13.0、服务器 1.14.0
    /// 仍报已最新): every update request — API first,
    /// raw fallback, version.json and dylib alike —
    /// carries a millisecond timestamp query plus
    /// Cache-Control / Pragma no-cache, over an
    /// ephemeral session with no local cache. Neither
    /// the raw CDN's 5-minute cache nor a local or
    /// proxy cache can hand back the previous build.
    private static let updateSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    private static func bustCache(_ url: URL) -> URL {
        var components = URLComponents(
            url: url, resolvingAgainstBaseURL: false)
        var items = components?.queryItems ?? []
        items.append(URLQueryItem(
            name: "t",
            value: String(Int(Date().timeIntervalSince1970 * 1000))))
        components?.queryItems = items
        return components?.url ?? url
    }

    private static func noCacheRequest(
        _ url: URL, timeout: TimeInterval
    ) -> URLRequest {
        var request = URLRequest(url: bustCache(url))
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")
        request.setValue("LCSetGo/\(LCSetGoInfo.version)",
                         forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = timeout
        return request
    }

    private static func apiRequest(_ url: URL) -> URLRequest {
        var request = noCacheRequest(url, timeout: 20)
        request.setValue("application/vnd.github.raw+json",
                         forHTTPHeaderField: "Accept")
        return request
    }

    private static func freshRequest(_ url: URL) -> URLRequest {
        noCacheRequest(url, timeout: 30)
    }

    /// API first, github.com raw redirect second, raw
    /// main last. Returns data + which route served it
    /// ("api" / "github" / "raw") for the log. The raw
    /// CDN ignores query strings (verified 1.14.1:
    /// unique t= still HIT the 5-minute cache), so
    /// the redirect route is what saves an API-403
    /// check from falsely reporting 已是最新.
    static func fetch(
        api: URL, github: URL, raw: URL
    ) async throws -> (Data, String) {
        func attempt(
            _ request: URLRequest, route: String
        ) async throws -> (Data, String) {
            let (data, response) = try await Self.updateSession.data(
                for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard status == 200, !data.isEmpty else {
                throw NSError(domain: "LCSetGo", code: status,
                              userInfo: [NSLocalizedDescriptionKey:
                                            "服务器返回 \(status)"])
            }
            return (data, route)
        }
        do {
            return try await attempt(apiRequest(api), route: "api")
        } catch {
            lcSetGoLog("api fetch failed (\(error.localizedDescription)), fallback github")
        }
        do {
            return try await attempt(freshRequest(github), route: "github")
        } catch {
            lcSetGoLog("github fetch failed (\(error.localizedDescription)), fallback raw")
        }
        return try await attempt(freshRequest(raw), route: "raw")
    }

    /// Sync the 单窗口 toggle from the real install
    /// state (panel open + after every toggle, so a
    /// failed install/uninstall rolls the switch back).
    private func refreshGlobalSwitch() {
        globalSwitch.setOn(
            LCSetGoGlobalCopy.isInstalled, animated: true)
    }

    private func globalCopyToggled(_ toggle: UISwitch) {
        let install = toggle.isOn
        toggle.isEnabled = false
        Task { @MainActor in
            do {
                if install {
                    try await LCSetGoGlobalCopy.install(
                        from: LCSetGoGlobalCopy.addOnDylib)
                } else {
                    try LCSetGoGlobalCopy.uninstall()
                }
            } catch {
                lcSetGoLog("global copy toggle failed: \(error.localizedDescription)")
                let alert = UIAlertController(
                    title: "单任务控制按钮",
                    message: error.localizedDescription,
                    preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "好", style: .default))
                present(alert, animated: true)
            }
            toggle.isEnabled = true
            refreshGlobalSwitch()
        }
    }

    private func updateButtonTapped() {
        guard !busy else { return }
        if hasUpdate {
            performUpdate()
        } else {
            checkForUpdate()
        }
    }

    private func setButtonTitle(_ title: String) {
        var config = checkButton.configuration
        config?.title = title
        checkButton.configuration = config
    }

    /// installIfNewer: manual tap installs directly
    /// (1.11.0); the panel-open auto check (1.13.0)
    /// only turns the button into the update entry.
    private func checkForUpdate(installIfNewer: Bool = true) {
        setBusy(true, title: "检查中…")
        Task { @MainActor in
            do {
                let (data, route) = try await Self.fetch(
                    api: LCSetGoInfo.apiVersionJSONURL,
                    github: LCSetGoInfo.githubVersionJSONURL,
                    raw: LCSetGoInfo.versionJSONURL)
                guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let remote = object["version"] as? String else {
                    throw NSError(domain: "LCSetGo", code: -1,
                                  userInfo: [NSLocalizedDescriptionKey: "更新信息解析失败"])
                }
                latestNotes = object["notes"] as? String ?? ""
                latestVersion = remote
                hasUpdate = Self.isVersion(remote, newerThan: LCSetGoInfo.version)
                lcSetGoLog("update check via=\(route) remote=\(remote) current=\(LCSetGoInfo.version)")
                // 1.11.0 (Jonny): a tap on 检查更新 with a
                // newer version installs directly; the
                // button carries 更新中… state. 1.13.0:
                // panel-open check leaves 更新到 x.x.x
                // on the button; tapping it installs.
                if hasUpdate {
                    if installIfNewer {
                        performUpdate()
                        return
                    }
                    setButtonTitle("更新到 \(remote)")
                } else {
                    setButtonTitle("已是最新")
                }
            } catch {
                hasUpdate = false
                setButtonTitle("检查失败，重试")
                lcSetGoLog("update check failed: \(error.localizedDescription)")
            }
            setBusy(false)
        }
    }

    private func performUpdate() {
        let target = latestVersion ?? ""
        setBusy(true, title: "更新中…")
        Task { @MainActor in
            do {
                // Stale-package guard: the target version string
                // is baked into the dylib. 1.18.3: try every
                // route in turn until one serves the target —
                // a stale first hit (CDN cache, wrong path)
                // must not dead-end on a rate-limited API retry
                // (Jonny 1.18.1 -> 1.18.2: api 403, github
                // stale, update failed).
                func looksLikeTarget(_ blob: Data) -> Bool {
                    blob.count > 10_000
                        && blob.range(of: Data(target.utf8)) != nil
                }
                let routes: [(String, URLRequest)] = [
                    ("api", Self.apiRequest(LCSetGoInfo.apiDylibURL)),
                    ("github", Self.freshRequest(LCSetGoInfo.githubDylibURL)),
                    ("raw", Self.freshRequest(LCSetGoInfo.dylibURL)),
                ]
                var data = Data()
                var route = "none"
                for (name, request) in routes {
                    do {
                        let (blob, response) = try await Self.updateSession.data(
                            for: request)
                        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                        guard status == 200, !blob.isEmpty else {
                            lcSetGoLog("download via \(name) failed (服务器返回 \(status))")
                            continue
                        }
                        if looksLikeTarget(blob) {
                            data = blob
                            route = name
                            break
                        }
                        lcSetGoLog("download via \(name) looks stale (no \(target), bytes=\(blob.count))")
                    } catch {
                        lcSetGoLog("download via \(name) failed (\(error.localizedDescription))")
                    }
                }
                guard looksLikeTarget(data) else {
                    throw NSError(domain: "LCSetGo", code: -4,
                                  userInfo: [NSLocalizedDescriptionKey:
                                                "插件更新下载失败：下载到的不是 \(target) 版，请稍后重试"])
                }
                lcSetGoLog("self-update download via=\(route) bytes=\(data.count)")
                let fm = FileManager.default
                let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let addOns = docs.appending(path: "Tweaks", directoryHint: .isDirectory)
                    .appending(path: "UIAddOns", directoryHint: .isDirectory)
                try fm.createDirectory(at: addOns, withIntermediateDirectories: true)
                let staging = addOns.appending(path: "LCSetGo-new.dylib")
                try data.write(to: staging, options: [.atomic])
                // Sign with LC's own signer, same as module-page import.
                guard let utilsClass = NSClassFromString("LCUtils") as? NSObject.Type,
                      utilsClass.responds(to: Selector(("signFilesWithURLs:completionHandler:"))) else {
                    throw NSError(domain: "LCSetGo", code: -2,
                                  userInfo: [NSLocalizedDescriptionKey:
                                                "新版已下载到 Tweaks/UIAddOns/LCSetGo-new.dylib，但当前 LiveContainer 无签名接口：请在模块页 UIAddOns 删旧 LCSetGo.dylib 后导入它，再重启 LiveContainer"])
                }
                let signed: (Bool, String?) = await withCheckedContinuation { continuation in
                    let block: @convention(block) (Bool, NSError?) -> Void = { success, error in
                        continuation.resume(returning: (success, error?.localizedDescription))
                    }
                    _ = utilsClass.perform(
                        Selector(("signFilesWithURLs:completionHandler:")),
                        with: [staging] as NSArray, with: block)
                }
                guard signed.0 else {
                    throw NSError(domain: "LCSetGo", code: -3,
                                  userInfo: [NSLocalizedDescriptionKey:
                                                "插件签名失败：\(signed.1 ?? "未知错误")。新版已留在 Tweaks/UIAddOns/LCSetGo-new.dylib，可在模块页手动导入"])
                }
                let dest = addOns.appending(path: "LCSetGo.dylib")
                if fm.fileExists(atPath: dest.path) {
                    _ = try fm.replaceItemAt(dest, withItemAt: staging)
                } else {
                    try fm.moveItem(at: staging, to: dest)
                }
                // 1.9.0: keep the global copy in sync.
                if LCSetGoGlobalCopy.isInstalled {
                    do {
                        try await LCSetGoGlobalCopy.install(from: dest)
                        lcSetGoLog("self-update global copy synced")
                    } catch {
                        lcSetGoLog("self-update global copy sync failed: \(error.localizedDescription)")
                    }
                }
                lcSetGoLog("self-update installed version=\(target), pending restart")
                setBusy(false)
                hasUpdate = false
                setButtonTitle("更新完毕，需重启")
                presentRestartAlert(version: target)
            } catch {
                setButtonTitle("更新失败，重试")
                lcSetGoLog("self-update failed: \(error.localizedDescription)")
                setBusy(false)
            }
        }
    }

    private func presentRestartAlert(version: String) {
        var message = "LCSetGo_\(version) 更新完毕，立即重启将自动重新打开 LiveContainer"
        if !latestNotes.isEmpty {
            message += "\n\n更新内容：\(latestNotes)"
        }
        let alert = UIAlertController(
            title: "LCSetGo 更新完毕",
            message: message,
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "稍后重启", style: .cancel))
        alert.addAction(UIAlertAction(title: "立即重启", style: .default) { _ in
            Self.relaunchHost()
        })
        present(alert, animated: true)
    }

    /// LC's own proven relaunch route (via SourceBox 1.0.114):
    /// LSApplicationWorkspace open own bundle ID, kill in the
    /// completion; livecontainer:// as fallback.
    static func relaunchHost() {
        func terminate() {
            lcSetGoLog("restart: terminating pid=\(getpid())")
            raise(SIGKILL); kill(getpid(), SIGKILL); _exit(0)
        }
        let bid = Bundle.main.bundleIdentifier ?? ""
        var killed = false
        func killOnce(_ why: String) {
            guard !killed else { return }
            killed = true
            lcSetGoLog("restart: kill why=\(why)")
            terminate()
        }
        func urlRoute() {
            guard let url = URL(string: "livecontainer://") else { killOnce("no-url"); return }
            UIApplication.shared.open(url, options: [:]) { ok in
                lcSetGoLog("restart: url open accepted=\(ok)")
                killOnce("url")
            }
        }
        if let wsClass = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type,
           let cfgClass = NSClassFromString("_LSOpenConfiguration") as? NSObject.Type,
           let ws = wsClass.perform(Selector(("defaultWorkspace")))?.takeUnretainedValue() as? NSObject,
           ws.responds(to: Selector(("openApplicationWithBundleIdentifier:configuration:completionHandler:"))) {
            let cfg = cfgClass.init()
            let sel = Selector(("openApplicationWithBundleIdentifier:configuration:completionHandler:"))
            typealias OpenFn = @convention(c) (AnyObject, Selector, NSString, AnyObject,
                                               @escaping (Bool, NSError?) -> Void) -> Void
            let fn = unsafeBitCast(ws.method(for: sel), to: OpenFn.self)
            for _ in 0..<2 {
                fn(ws, sel, bid as NSString, cfg) { ok, error in
                    if ok { killOnce("workspace") }
                    else {
                        lcSetGoLog("restart: workspace failed \(error?.localizedDescription ?? "?")")
                        urlRoute()
                    }
                }
            }
        } else {
            urlRoute()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { killOnce("timeout") }
    }

    private func setBusy(_ busy: Bool, title: String? = nil) {
        self.busy = busy
        if let title { setButtonTitle(title) }
        checkButton.isEnabled = !busy
    }

    static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        func parts(_ version: String) -> [Int] {
            version.split(separator: ".").map { Int($0) ?? 0 }
        }
        let a = parts(candidate), b = parts(current)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}

// MARK: - StikJIT (1.27.0, merged from LCStikJIT 0.1.0)
//
// Standalone plugin proven on Jonny's device
// 2026-12-31 (multitask guest, JIT opened), then
// merged here per Jonny: panel switch (default
// off) + import-pairing button, full-width row in
// the system group.
//
// - Host UI process only: startIfEnabled is called
//   from the hostUI branch of lcSetGoStart, so the
//   global copy (inactive in host) and guest
//   processes never run it.
// - Switch off = no openURL hook installed, no
//   prewarm, zero effect. Once installed (first
//   switch-on) the hook cannot be uninstalled, so
//   the callback re-checks the switch and passes
//   every URL through while off.
// - On: intercepts stikjit:// URLs carrying pid=
//   (multitask flow), runs the proven ZCJIT payload
//   (StikJIT 2.0.1, payload 1.0.2, zip sha256
//   aa47b955…24ca verified at build time)
//   unmodified in the host process: payload NOT
//   embedded (1.28.0 slim, Jonny): downloaded on
//   first switch-on from LCTweaks ZCJIT manifest
//   (version.json url+sha256+size verified),
//   unzipped to Documents/LCStikJIT/payload,
//   signed with the LC certificate when the LCUtils
//   signer is available, then dlopened. ZCJITMain
//   expects a LiveProcessHandler class (appex);
//   the host has none, so a minimal one is
//   registered dynamically (retrievedAppInfo + nil
//   extensionContext), host process only, refusing
//   to shadow the real appex class.
// - Switch also drives LC's own JIT-tool setting
//   (Jonny 2026-12-31): on = save the current
//   app-group LCJITEnablerType, then set it to 1
//   (StikDebug, the value that makes LC emit the
//   stikjit:// pid URLs we intercept); off =
//   restore the saved original. Launch with the
//   switch persisted on re-applies =1 keeping the
//   original record; off at launch = untouched.
//   Suite via LCSharedUtils.appGroupID, same route
//   as darkModeIcon (LC's appGroupUserDefault is
//   UserDefaults(suiteName: appGroupID())). Suite
//   unavailable = log only, interception still
//   works, never crash.
// - Classic URLs (no pid) always pass through.
// - Any failure before attach falls back to
//   opening the original stikjit:// URL
//   (StikDebug). Fail-closed everywhere: missing
//   class/method/pairing/payload = log + fallback,
//   never crash the host.

@_silgen_name("LCStikJITInstallOpenURLHook")
func lcStikJITInstallOpenURLHook(
    _ callback: @convention(c) (UnsafePointer<CChar>) -> Bool
) -> Bool

@_silgen_name("LCStikJITOpenOriginalURL")
func lcStikJITOpenOriginalURL(_ url: UnsafePointer<CChar>)

@_silgen_name("LCSetGoWakeScene")
func lcSetGoWakeScene(_ decoratedVC: NSObject) -> Bool
@_silgen_name("LCStikJITSetAppInfo")
func lcStikJITSetAppInfo(_ info: NSDictionary) -> Bool

/// Same log file as the standalone plugin:
/// Documents/LCStikJIT/addon.log, prefix [StikJIT].
/// 1.27.0 续4 (Jonny log 19M): writes serialized
/// (concurrent sessions interleaved lines), file
/// capped ~512K keeping the tail, repetitive
/// payload spam coalesced into count summaries.
private let lcStikJITLogLock = NSLock()
private var lcStikJITSpamCounts: [String: Int] = [:]
private var lcStikJITSpamLastSummary = Date()

func lcStikJITLog(_ message: String) {
    let spamKeys = [
        "Handling signal",
        "Failed to extract registers",
    ]
    lcStikJITLogLock.lock()
    defer { lcStikJITLogLock.unlock() }
    func flushSpam() {
        guard !lcStikJITSpamCounts.isEmpty else {
            return
        }
        let summary = lcStikJITSpamCounts
            .sorted { $0.key < $1.key }
            .map { "\($0.key) x\($0.value)" }
            .joined(separator: ", ")
        lcStikJITSpamCounts = [:]
        lcStikJITSpamLastSummary = Date()
        lcStikJITWriteLogLine(
            "payload spam coalesced: \(summary)")
    }
    if let key = spamKeys.first(where: {
        message.contains($0)
    }) {
        lcStikJITSpamCounts[key, default: 0] += 1
        let total = lcStikJITSpamCounts.values
            .reduce(0, +)
        if total >= 1000
            || Date().timeIntervalSince(
                lcStikJITSpamLastSummary) >= 30 {
            flushSpam()
        }
        return
    }
    flushSpam()
    lcStikJITWriteLogLine(message)
}

/// Caller holds lcStikJITLogLock.
private func lcStikJITWriteLogLine(_ message: String) {
    let fm = FileManager.default
    guard let docs = fm.urls(for: .documentDirectory,
                             in: .userDomainMask).first
    else { return }
    let dir = docs.appending(path: "LCStikJIT",
                             directoryHint: .isDirectory)
    try? fm.createDirectory(at: dir,
                            withIntermediateDirectories: true)
    let url = dir.appending(path: "addon.log")
    if let size = (try? fm.attributesOfItem(
            atPath: url.path)[.size] as? NSNumber)?
            .intValue, size > 512 * 1024,
       let data = try? Data(contentsOf: url) {
        var tail = data.suffix(256 * 1024)
        if let nl = tail.firstIndex(of: 0x0A) {
            tail = tail[tail.index(after: nl)...]
        }
        try? Data(tail).write(to: url, options: .atomic)
    }
    let line = "\(Date()) [StikJIT] \(message)\n"
    if let handle = try? FileHandle(forWritingTo: url) {
        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        try? handle.close()
    } else {
        try? line.write(to: url, atomically: true,
                        encoding: .utf8)
    }
}

final class LCSetGoStikJIT {
    static let shared = LCSetGoStikJIT()
    static let defaultsKey = "LCSetGoStikJIT"
    static let payloadVersion = "1.0.2"
    static let engineVersion = "StikJIT 2.0.1"
    /// 1.28.0 slim: payload download manifest
    /// (same channel as ZC内置JIT).
    static let payloadManifestURL =
        "https://raw.githubusercontent.com/"
        + "Jonny-Zhou/LCTweaks/main/ZCJIT/version.json"
    enum PayloadState: Equatable {
        case notDownloaded
        case downloading
        case ready
        case failed(String)
        var label: String {
            switch self {
            case .notDownloaded: return "载荷未下载"
            case .downloading: return "载荷下载中…"
            case .ready: return "载荷已就绪"
            case .failed: return "载荷下载失败，关开开关重试"
            }
        }
    }
    private(set) var payloadState: PayloadState =
        .notDownloaded
    /// Panel refresh hook (main queue).
    var onPayloadStateChange: (() -> Void)?
    private let payloadStateLock = NSLock()
    private func setPayloadState(_ state: PayloadState) {
        payloadStateLock.lock()
        payloadState = state
        payloadStateLock.unlock()
        lcStikJITLog("payload state: \(state.label)")
        DispatchQueue.main.async { [weak self] in
            self?.onPayloadStateChange?()
            if case .failed(let message) = state {
                self?.presentPayloadFailAlert(message)
            }
        }
    }
    private func presentPayloadFailAlert(
        _ message: String
    ) {
        guard let scene = UIApplication.shared
                .connectedScenes.first
                as? UIWindowScene,
              var top = scene.windows.first(where: {
                  $0.isKeyWindow })?.rootViewController
        else { return }
        while let presented = top.presentedViewController {
            top = presented
        }
        if top is UIAlertController { return }
        let alert = UIAlertController(
            title: "StikJIT 载荷下载失败",
            message: message
                + "\n关开 StikJIT 开关可重试。",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(
            title: "好", style: .default))
        top.present(alert, animated: true)
    }
    func refreshPayloadState() {
        if payloadFilesReady() {
            if payloadState != .ready {
                setPayloadState(.ready)
            }
        } else if payloadState == .ready {
            setPayloadState(.notDownloaded)
        }
    }
    private func payloadFilesReady() -> Bool {
        guard let payloadDir, let zcjitBinary else {
            return false
        }
        let fm = FileManager.default
        let stikjitBinary = payloadDir.appending(
            path: "ZCJIT.framework/Frameworks/"
                + "StikJIT.framework/StikJIT")
        func size(_ url: URL) -> Int {
            (try? fm.attributesOfItem(
                atPath: url.path)[.size]
                as? NSNumber)?.intValue ?? 0
        }
        // Legacy embedded sizes (1.0.2) or a
        // downloaded payload with version record.
        if size(zcjitBinary) == 124576
            && size(stikjitBinary) == 3206432 {
            return true
        }
        let record = payloadDir.appending(
            path: "payload-version.txt")
        return size(zcjitBinary) > 0
            && size(stikjitBinary) > 0
            && fm.fileExists(atPath: record.path)
    }
    /// LC 设置-JIT 工具, app-group defaults.
    /// JITEnablerType: 0 SideJITServer, 1 StikDebug.
    static let jitEnablerKey = "LCJITEnablerType"
    static let stikDebugValue = 1
    /// Saved original LCJITEnablerType (standard
    /// defaults); absent = we hold no record.
    static let originalJITEnablerKey =
        "LCSetGoStikJITOriginalJITEnabler"

    /// Panel switch, default off.
    static var enabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private let queue = DispatchQueue(
        label: "app.jonny.lcsetgo.stikjit.serial",
        qos: .userInitiated)
    private var hookInstalled = false
    private var prewarmed = false
    // 1.27.0 续2 (Jonny 多客体占用): session
    // lifecycle per pid. The payload's enableJIT
    // blocks for the whole guest session and its
    // ZCJITMain serializes on an internal queue
    // (ZC runs one helper process per attach; in
    // host we cannot), so a stale session can
    // queue the next guest's attach past its JIT
    // timeout ("StikDebug没有响应"). Sessions
    // are tracked/deduped here, each intercept
    // runs on its own thread, a watchdog falls
    // back to the original URL, and a session
    // that already fell back never attaches late.
    private struct Session {
        var startedAt = Date()
        var attachedAt: Date?
        var fellBack = false
        var engineStarted = false
        var superseded = false
        var abandoned = false
    }
    private var sessions: [Int32: Session] = [:]
    private var endedPIDs: [Int32: Date] = [:]
    private let sessionLock = NSLock()
    /// Serializes SetAppInfo + ZCJITMain: appInfo
    /// is a single global the payload reads at
    /// entry, so concurrent payload runs would
    /// cross pid/pairing. Waiting sessions are
    /// rescued by the watchdog, then skipped as
    /// stale instead of attaching late.
    private var payloadLock = NSLock()
    static let attachWatchdogSeconds: TimeInterval = 35

    private var docsDir: URL? {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask).first
    }
    private var baseDir: URL? {
        docsDir?.appending(path: "LCStikJIT",
                           directoryHint: .isDirectory)
    }
    private var payloadDir: URL? {
        baseDir?.appending(path: "payload",
                           directoryHint: .isDirectory)
    }
    private var zcjitBinary: URL? {
        payloadDir?.appending(
            path: "ZCJIT.framework/ZCJIT")
    }
    static var pairingDestination: URL? {
        FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask).first?
            .appending(path: "LCStikJIT/pairingFile.plist")
    }

    /// Host launch: switch off = nothing installed,
    /// LC JIT tool untouched. Switch on = re-apply
    /// StikDebug (original record kept), then hook.
    func startIfEnabled() {
        guard Self.enabled else {
            lcSetGoLog("stikjit switch off, inactive")
            return
        }
        Self.applyStikDebugTool(reason: "launch")
        ensurePayloadDownload()
        activate(reason: "launch")
    }

    static func switchFlipped(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: defaultsKey)
        lcSetGoLog("stikjit switch=\(on)")
        lcStikJITLog("switch=\(on)")
        if on {
            applyStikDebugTool(reason: "panel")
            shared.ensurePayloadDownload()
            shared.activate(reason: "panel")
        } else {
            restoreOriginalTool()
        }
        // Off: hook (if ever installed) passes every
        // URL through; no prewarm, no attach.
    }

    // MARK: - LC JIT tool auto-select

    /// App-group suite, same route as darkModeIcon:
    /// LCSharedUtils.appGroupID -> suiteName. LC's
    /// appGroupUserDefault is exactly that suite.
    /// Nil fails closed (log, no crash).
    private static func appGroupDefaults()
        -> UserDefaults? {
        guard let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
              cls.responds(to: Selector(("appGroupID"))),
              let gid = cls.perform(
                Selector(("appGroupID")))?
                .takeUnretainedValue() as? String,
              let suite = UserDefaults(suiteName: gid)
        else { return nil }
        return suite
    }

    /// Switch on (or launch re-apply): record the
    /// current LCJITEnablerType once, then force
    /// StikDebug (1) so LC emits stikjit:// pid
    /// URLs. An existing record is never
    /// overwritten, so launch re-apply and manual
    /// tool changes while on cannot poison the
    /// value restored on switch-off. Already 1
    /// with no record records 1 (off restores 1,
    /// i.e. stays StikDebug, as the user had it).
    /// Missing key reads as 0 (SideJITServer, LC
    /// default) and restores as explicit 0.
    static func applyStikDebugTool(reason: String) {
        guard let suite = appGroupDefaults() else {
            lcStikJITLog(
                "jit tool: app-group suite unavailable "
                + "(\(reason)), cannot set StikDebug; "
                + "interception still active")
            lcSetGoLog(
                "stikjit jit tool suite unavailable")
            return
        }
        let current = suite.integer(
            forKey: jitEnablerKey)
        let hasRecord = UserDefaults.standard.object(
            forKey: originalJITEnablerKey) != nil
        if !hasRecord {
            UserDefaults.standard.set(
                current, forKey: originalJITEnablerKey)
        }
        if current != stikDebugValue {
            suite.set(stikDebugValue,
                      forKey: jitEnablerKey)
            suite.synchronize()
        }
        let original = UserDefaults.standard.integer(
            forKey: originalJITEnablerKey)
        lcStikJITLog(
            "jit tool (\(reason)): "
            + "\(current)->\(stikDebugValue) "
            + "(StikDebug), original saved=\(original)"
            + (hasRecord ? " (record kept)" : ""))
        lcSetGoLog(
            "stikjit jit tool \(current)->"
            + "\(stikDebugValue) original=\(original)")
    }

    /// Switch off: restore the saved original even
    /// if the user changed the tool manually while
    /// the switch was on (simple, predictable),
    /// then clear the record. No record = leave
    /// LC's setting untouched. Suite unavailable =
    /// keep the record so a later off/on cycle can
    /// still restore; log it.
    static func restoreOriginalTool() {
        guard UserDefaults.standard.object(
            forKey: originalJITEnablerKey) != nil
        else {
            lcStikJITLog(
                "jit tool restore: no saved original, "
                + "LC setting untouched")
            return
        }
        let original = UserDefaults.standard.integer(
            forKey: originalJITEnablerKey)
        guard let suite = appGroupDefaults() else {
            lcStikJITLog(
                "jit tool restore: app-group suite "
                + "unavailable, record kept "
                + "(original=\(original))")
            lcSetGoLog(
                "stikjit jit tool restore suite "
                + "unavailable, record kept")
            return
        }
        let current = suite.integer(
            forKey: jitEnablerKey)
        suite.set(original, forKey: jitEnablerKey)
        suite.synchronize()
        UserDefaults.standard.removeObject(
            forKey: originalJITEnablerKey)
        lcStikJITLog(
            "jit tool restore: \(current)->\(original)"
            + (current != stikDebugValue
                ? " (tool was changed while switch on)"
                : ""))
        lcSetGoLog(
            "stikjit jit tool restore "
            + "\(current)->\(original)")
    }

    /// Remove stale result/progress files (payload
    /// progress spam reached 9-15MB per file).
    /// Folder stays: pairing, payload, DDI, log.
    private func cleanStaleResultFiles() {
        guard let baseDir else { return }
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(
            atPath: baseDir.path)) ?? []
        var removed = 0
        for name in names
        where name.hasPrefix("result-")
            || name.hasPrefix("result.") {
            try? fm.removeItem(
                at: baseDir.appending(path: name))
            removed += 1
        }
        if removed > 0 {
            lcStikJITLog(
                "cleaned \(removed) stale "
                + "result/progress file(s)")
        }
    }

    private func activate(reason: String) {
        cleanStaleResultFiles()
        if !hookInstalled {
            let ok = lcStikJITInstallOpenURLHook { urlPtr in
                let urlString = String(cString: urlPtr)
                return LCSetGoStikJIT.shared
                    .handleOpenURL(urlString)
            }
            hookInstalled = ok
            lcStikJITLog(
                "activate (\(reason)) setgo "
                + "v\(LCSetGoInfo.version) payload "
                + "\(Self.payloadVersion) "
                + "\(Self.engineVersion) "
                + "openURL hook installed=\(ok)")
            lcSetGoLog("stikjit hook installed=\(ok)")
            guard ok else { return }
        }
        if !prewarmed {
            prewarmed = true
            queue.async { [weak self] in
                self?.prewarm()
            }
        }
    }

    /// Returns true when the URL is swallowed
    /// (switch on + multitask stikjit with pid).
    /// Everything else passes through untouched.
    func handleOpenURL(_ urlString: String) -> Bool {
        guard Self.enabled else { return false }
        guard let url = URL(string: urlString),
              url.scheme?.lowercased() == "stikjit"
        else { return false }
        let items = URLComponents(
            url: url, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        let pidValue = items.first(
            where: { $0.name == "pid" })?.value
        guard let pidValue, let pid = Int32(pidValue),
              pid > 0 else {
            lcStikJITLog(
                "classic stikjit URL (no pid), "
                + "pass through: \(urlString)")
            return false
        }
        let scriptData = items.first(
            where: { $0.name == "script-data" })?.value
            ?? ""
        lcStikJITLog(
            "intercept multitask stikjit pid=\(pid) "
            + "script=\(!scriptData.isEmpty)")
        sessionLock.lock()
        if let existing = sessions[pid] {
            sessionLock.unlock()
            lcStikJITLog(
                "duplicate intercept pid=\(pid) "
                + "state=\(existing.attachedAt != nil ? "attached" : "pending")"
                + " fellBack=\(existing.fellBack), "
                + "swallowed (session already tracked)")
            return true
        }
        // Latest intercept wins: older sessions not
        // yet at the engine are superseded instead
        // of piling behind a stale session.
        var supersededPIDs: [Int32] = []
        for (oldPID, var old) in sessions
        where old.attachedAt == nil
            && !old.engineStarted && !old.fellBack {
            old.superseded = true
            old.fellBack = true
            sessions[oldPID] = old
            supersededPIDs.append(oldPID)
        }
        let reused = endedPIDs[pid] != nil
        sessions[pid] = Session()
        let active = sessions.keys.sorted()
        sessionLock.unlock()
        lcStikJITLog(
            "session start pid=\(pid)"
            + (reused ? " (pid reused)" : "")
            + " active=\(active)"
            + (supersededPIDs.isEmpty ? ""
               : " superseded="
                 + "\(supersededPIDs.sorted())"))
        // Own thread per intercept: a stale session
        // blocking in the payload must not queue
        // this guest behind it on a serial queue.
        DispatchQueue.global(qos: .userInitiated)
            .async { [weak self] in
                self?.attach(pid: pid,
                             scriptBase64: scriptData,
                             originalURL: urlString)
            }
        // Watchdog: not attached in time (queued
        // behind a stale session, engine hung) =
        // hand the guest to StikDebug via the
        // original URL instead of letting its JIT
        // check time out with no response.
        DispatchQueue.global(qos: .utility)
            .asyncAfter(deadline: .now()
                + Self.attachWatchdogSeconds)
            { [weak self] in
                self?.watchdog(pid: pid,
                               originalURL: urlString)
            }
        return true
    }

    // MARK: - Pairing import (panel button)

    /// Copy a user-picked pairing file to
    /// Documents/LCStikJIT/pairingFile.plist.
    /// Returns nil on success, error text on
    /// failure. Validates the file parses as a
    /// plist dictionary before replacing, so a
    /// wrong pick never clobbers a working pairing.
    static func importPairing(from picked: URL) -> String? {
        let scoped = picked.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                picked.stopAccessingSecurityScopedResource()
            }
        }
        guard let dest = pairingDestination else {
            return "找不到 Documents 目录"
        }
        do {
            let data = try Data(contentsOf: picked)
            let parsed = try PropertyListSerialization
                .propertyList(from: data, options: [],
                              format: nil)
            guard parsed is [String: Any] else {
                lcStikJITLog(
                    "pairing import rejected: "
                    + "not a plist dictionary "
                    + "(\(picked.lastPathComponent))")
                return "这个文件不是配对文件（plist 格式不对）"
            }
            let fm = FileManager.default
            try fm.createDirectory(
                at: dest.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: dest, options: .atomic)
            lcStikJITLog(
                "pairing imported: "
                + "\(picked.lastPathComponent) "
                + "(\(data.count) B) -> "
                + "Documents/LCStikJIT/pairingFile.plist")
            lcSetGoLog("stikjit pairing imported "
                       + "\(data.count) B")
            // New pairing may unblock prewarm.
            if enabled {
                shared.prewarmed = false
                shared.activate(reason: "pairing import")
            }
            return nil
        } catch {
            lcStikJITLog(
                "pairing import failed: "
                + error.localizedDescription)
            return error.localizedDescription
        }
    }

    // MARK: - Payload seeding / signing

    private func ensurePayload() -> Bool {
        if payloadFilesReady() {
            if payloadState != .ready {
                setPayloadState(.ready)
            }
            lcStikJITLog("payload present")
            return true
        }
        // Missing: kick download; this attach /
        // prewarm falls back / skips, next one
        // after download succeeds uses payload.
        ensurePayloadDownload()
        return false
    }

    /// Download payload zip per ZCJIT manifest,
    /// verify size+sha256, unzip into payloadDir,
    /// sign, then prewarm. No-op when ready or
    /// already downloading.
    func ensurePayloadDownload() {
        if payloadFilesReady() {
            if payloadState != .ready {
                setPayloadState(.ready)
            }
            return
        }
        payloadStateLock.lock()
        if payloadState == .downloading {
            payloadStateLock.unlock()
            return
        }
        payloadState = .downloading
        payloadStateLock.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.onPayloadStateChange?()
        }
        lcStikJITLog("payload download start")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 60
        let session = URLSession(configuration: config)
        func fail(_ message: String) {
            lcStikJITLog("payload download failed: "
                         + message)
            self.setPayloadState(.failed(message))
        }
        // 1.28.1: raw.githubusercontent.com alone
        // is unreachable for some mainland networks
        // (NSURLErrorBadURL / 错误的URL). Same
        // multi-route approach as self-update, plus
        // jsDelivr CDN mirror: api -> github raw
        // redirect -> jsdelivr -> raw/manifest url.
        // 1.28.20: validation lives inside each
        // route attempt. A 200 with an unparseable
        // manifest, or a zip whose size/sha256
        // does not match that manifest (e.g.
        // jsDelivr @main serving one side stale),
        // falls through to the next route; only
        // when every route fails do we report
        // failure. Note the sha256 comes from the
        // same manifest, not pinned in code: it
        // catches corruption and stale/mismatched
        // pairs, not a mirror substituting both
        // manifest and zip together.
        func fetchRoutes(
            _ routes: [(String, String)],
            from start: Int = 0,
            validate: @escaping (Data) -> String?,
            _ done: @escaping (Data?, Int) -> Void
        ) {
            func attempt(_ i: Int) {
                if i >= routes.count {
                    done(nil, i); return
                }
                let (name, urlString) = routes[i]
                guard let url = URL(string: urlString)
                else { attempt(i + 1); return }
                var request = URLRequest(url: url)
                request.cachePolicy =
                    .reloadIgnoringLocalCacheData
                request.setValue(
                    "LCSetGo/\(LCSetGoInfo.version)",
                    forHTTPHeaderField: "User-Agent")
                if name == "api" {
                    request.setValue(
                        "application/vnd.github.raw+json",
                        forHTTPHeaderField: "Accept")
                }
                session.dataTask(with: request) {
                    data, response, error in
                    let status = (response
                        as? HTTPURLResponse)?
                        .statusCode ?? -1
                    if let error {
                        lcStikJITLog(
                            "payload fetch \(name) failed "
                            + "(\(error.localizedDescription) "
                            + "code=\((error as NSError).code))")
                        attempt(i + 1); return
                    }
                    guard status == 200, let data,
                          !data.isEmpty else {
                        lcStikJITLog(
                            "payload fetch \(name) "
                            + "status=\(status)")
                        attempt(i + 1); return
                    }
                    if let reason = validate(data) {
                        lcStikJITLog(
                            "payload fetch \(name) "
                            + "rejected: \(reason), "
                            + "trying next route")
                        attempt(i + 1); return
                    }
                    lcStikJITLog(
                        "payload fetch \(name) ok "
                        + "\(data.count) B")
                    done(data, i)
                }.resume()
            }
            attempt(start)
        }
        let manifestRoutes: [(String, String)] = [
            ("api", "https://api.github.com/repos/"
                + "Jonny-Zhou/LCTweaks/contents/"
                + "ZCJIT/version.json"),
            ("github", "https://github.com/"
                + "Jonny-Zhou/LCTweaks/raw/refs/heads/"
                + "main/ZCJIT/version.json"),
            ("jsdelivr", "https://cdn.jsdelivr.net/gh/"
                + "Jonny-Zhou/LCTweaks@main/"
                + "ZCJIT/version.json"),
            ("raw", Self.payloadManifestURL),
        ]
        func parseManifest(_ data: Data)
            -> (version: String, url: String,
                sha: String, size: Int?)? {
            guard let obj = try? JSONSerialization
                    .jsonObject(with: data)
                    as? [String: Any],
                  let version = obj["version"] as? String,
                  let url = obj["url"] as? String,
                  let sha = obj["sha256"] as? String
            else { return nil }
            return (version, url, sha,
                    obj["size"] as? Int)
        }
        func attemptManifest(_ from: Int) {
        fetchRoutes(manifestRoutes, from: from,
                    validate: { data in
            parseManifest(data) == nil
                ? "manifest parse failed" : nil
        }) { [weak self] data, manifestIndex in
            guard let self else { return }
            guard let data,
                  let manifest = parseManifest(data)
            else {
                fail("载荷清单下载失败（网络无法访问 GitHub，请换网络或开代理后重试）")
                return
            }
            let version = manifest.version
            let urlString = manifest.url
            let sha = manifest.sha
            let expectedSize = manifest.size
            lcStikJITLog("payload manifest version="
                         + "\(version) size="
                         + "\(expectedSize ?? -1) url="
                         + urlString)
            let zipRoutes: [(String, String)] = [
                ("api", "https://api.github.com/repos/"
                    + "Jonny-Zhou/LCTweaks/contents/"
                    + "ZCJIT/ZCJIT.framework.zip"),
                ("github", "https://github.com/"
                    + "Jonny-Zhou/LCTweaks/raw/refs/heads/"
                    + "main/ZCJIT/ZCJIT.framework.zip"),
                ("jsdelivr",
                 "https://cdn.jsdelivr.net/gh/"
                    + "Jonny-Zhou/LCTweaks@main/"
                    + "ZCJIT/ZCJIT.framework.zip"),
                ("raw", urlString),
            ]
            var zipMismatchSeen = false
            fetchRoutes(zipRoutes, validate: { data in
                if let expectedSize,
                   data.count != expectedSize {
                    zipMismatchSeen = true
                    return "size mismatch "
                        + "\(data.count) != "
                        + "\(expectedSize)"
                }
                let digest = SHA256.hash(data: data)
                    .map { String(format: "%02x", $0) }
                    .joined()
                if digest.lowercased()
                    != sha.lowercased() {
                    zipMismatchSeen = true
                    return "sha256 mismatch"
                }
                return nil
            }) { [weak self] zipData, _ in
                guard let self else { return }
                guard let zipData else {
                    // Every zip route mismatched this
                    // manifest (or was unreachable):
                    // the manifest itself may be the
                    // stale side, so try the next
                    // manifest route before failing.
                    if zipMismatchSeen,
                       manifestIndex + 1
                        < manifestRoutes.count {
                        lcStikJITLog(
                            "payload zip routes "
                            + "exhausted, trying next "
                            + "manifest route")
                        attemptManifest(
                            manifestIndex + 1)
                    } else {
                        fail("载荷下载失败（网络无法访问 GitHub，请换网络或开代理后重试）")
                    }
                    return
                }
                lcStikJITLog("payload zip verified "
                             + "\(zipData.count) B sha256 ok")
                guard let payloadDir = self.payloadDir
                else { fail("no payload dir"); return }
                do {
                    try Self.unzipPayload(
                        zipData, to: payloadDir)
                    try version.write(
                        to: payloadDir.appending(
                            path: "payload-version.txt"),
                        atomically: true,
                        encoding: .utf8)
                } catch {
                    fail("unzip: "
                         + error.localizedDescription)
                    return
                }
                guard self.payloadFilesReady() else {
                    fail("payload files incomplete")
                    return
                }
                let zc = payloadDir.appending(
                    path: "ZCJIT.framework/ZCJIT")
                let st = payloadDir.appending(
                    path: "ZCJIT.framework/Frameworks/"
                        + "StikJIT.framework/StikJIT")
                self.signPayload([zc, st])
                self.setPayloadState(.ready)
                lcStikJITLog("payload ready version="
                             + version)
                if Self.enabled {
                    self.prewarmed = false
                    self.activate(
                        reason: "payload downloaded")
                }
            }
        }
        }
        attemptManifest(0)
    }

    /// Minimal zip extractor: central directory,
    /// stored + deflate (Compression framework).
    /// Only ZCJIT.framework/ entries, no traversal.
    private static func unzipPayload(
        _ data: Data, to dest: URL
    ) throws {
        let bytes = [UInt8](data)
        func u16(_ o: Int) -> Int {
            Int(bytes[o]) | Int(bytes[o + 1]) << 8
        }
        func u32(_ o: Int) -> Int {
            Int(bytes[o]) | Int(bytes[o + 1]) << 8
                | Int(bytes[o + 2]) << 16
                | Int(bytes[o + 3]) << 24
        }
        // Find End Of Central Directory.
        var eocd = -1
        var i = bytes.count - 22
        while i >= 0 {
            if u32(i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else {
            throw NSError(domain: "LCSetGoZip",
                          code: 1, userInfo: [
                NSLocalizedDescriptionKey: "no EOCD"])
        }
        let count = u16(eocd + 10)
        var offset = u32(eocd + 16)
        let fm = FileManager.default
        try fm.createDirectory(
            at: dest, withIntermediateDirectories: true)
        for _ in 0..<count {
            guard offset + 46 <= bytes.count,
                  u32(offset) == 0x02014b50 else {
                throw NSError(domain: "LCSetGoZip",
                              code: 2, userInfo: [
                    NSLocalizedDescriptionKey:
                        "bad central directory"])
            }
            let method = u16(offset + 10)
            let compSize = u32(offset + 20)
            let uncompSize = u32(offset + 24)
            let nameLen = u16(offset + 28)
            let extraLen = u16(offset + 30)
            let commentLen = u16(offset + 32)
            let localOffset = u32(offset + 42)
            let name = String(
                bytes: bytes[(offset + 46)
                    ..< (offset + 46 + nameLen)],
                encoding: .utf8) ?? ""
            offset += 46 + nameLen + extraLen
                + commentLen
            if name.hasSuffix("/") { continue }
            guard name.hasPrefix("ZCJIT.framework/"),
                  !name.contains("..") else { continue }
            guard localOffset + 30 <= bytes.count,
                  u32(localOffset) == 0x04034b50 else {
                throw NSError(domain: "LCSetGoZip",
                              code: 3, userInfo: [
                    NSLocalizedDescriptionKey:
                        "bad local header \(name)"])
            }
            let lNameLen = u16(localOffset + 26)
            let lExtraLen = u16(localOffset + 28)
            let dataStart = localOffset + 30
                + lNameLen + lExtraLen
            guard dataStart + compSize <= bytes.count
            else {
                throw NSError(domain: "LCSetGoZip",
                              code: 4, userInfo: [
                    NSLocalizedDescriptionKey:
                        "truncated \(name)"])
            }
            let comp = Array(
                bytes[dataStart ..< dataStart + compSize])
            let out: [UInt8]
            if method == 0 {
                out = comp
            } else if method == 8 {
                var dst = [UInt8](
                    repeating: 0, count: uncompSize)
                let written = comp.withUnsafeBufferPointer {
                    src in
                    dst.withUnsafeMutableBufferPointer {
                        dstBuf in
                        compression_decode_buffer(
                            dstBuf.baseAddress!,
                            uncompSize,
                            src.baseAddress!, compSize,
                            nil, COMPRESSION_ZLIB)
                    }
                }
                guard written == uncompSize else {
                    throw NSError(domain: "LCSetGoZip",
                                  code: 5, userInfo: [
                        NSLocalizedDescriptionKey:
                            "inflate \(name) "
                            + "\(written)/\(uncompSize)"])
                }
                out = dst
            } else {
                throw NSError(domain: "LCSetGoZip",
                              code: 6, userInfo: [
                    NSLocalizedDescriptionKey:
                        "method \(method) \(name)"])
            }
            let target = dest.appending(path: name)
            try fm.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try Data(out).write(to: target,
                                options: .atomic)
            if name.hasSuffix("/ZCJIT")
                || name.hasSuffix("/StikJIT") {
                try? fm.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: target.path)
            }
        }
    }

    private func signPayload(_ urls: [URL]) {
        guard let cls = NSClassFromString("LCUtils")
                as? NSObject.Type,
              cls.responds(to: Selector(
                ("signFilesWithURLs:completionHandler:")))
        else {
            lcStikJITLog(
                "sign skipped: LCUtils signer missing, "
                + "trying adhoc payload as-is")
            return
        }
        let sem = DispatchSemaphore(value: 0)
        var result = "timeout"
        let block: @convention(block)
            (Bool, NSError?) -> Void = { ok, error in
            result = "ok=\(ok) "
                + (error?.localizedDescription ?? "")
            sem.signal()
        }
        _ = cls.perform(
            Selector(
                ("signFilesWithURLs:completionHandler:")),
            with: urls as NSArray, with: block)
        _ = sem.wait(timeout: .now() + 60)
        lcStikJITLog("payload sign \(result)")
    }

    // MARK: - Pairing file search

    /// 1.27.0 续3 (Jonny): panel 已导入 state;
    /// same search paths as findPairingFile,
    /// without log spam.
    static func hasPairingFile() -> Bool {
        pairingFilePath(log: false) != nil
    }

    private func findPairingFile() -> String? {
        Self.pairingFilePath(log: true)
    }

    private static func pairingFilePath(
        log: Bool
    ) -> String? {
        let fm = FileManager.default
        var bases: [URL] = []
        if let docs = fm.urls(
            for: .documentDirectory,
            in: .userDomainMask).first {
            bases.append(docs)
        }
        if let cls = NSClassFromString("LCSharedUtils")
                as? NSObject.Type,
           cls.responds(to: Selector(("appGroupID"))),
           let gid = cls.perform(
                Selector(("appGroupID")))?
                .takeUnretainedValue() as? String,
           let group = fm.containerURL(
                forSecurityApplicationGroupIdentifier:
                    gid) {
            bases.append(group)
        }
        let relatives = [
            "LCStikJIT/pairingFile.plist",
            "StikJIT/pairingFile.plist",
            "ZCModules/StikJIT/pairingFile.plist",
            "pairingFile.plist",
            "PairingFile_RemoteRP.plist",
            "ALTPairingFile.plist",
            "PairingFile_Lockdown.plist",
            "SideStore/pairingFile.plist",
        ]
        for base in bases {
            for rel in relatives {
                let path = base.appending(path: rel).path
                if fm.fileExists(atPath: path) {
                    if log {
                        lcStikJITLog(
                            "pairing file found: \(rel)")
                    }
                    return path
                }
            }
        }
        if log {
            lcStikJITLog(
                "pairing file NOT found; import it "
                + "from the Set panel or put it at "
                + "Documents/LCStikJIT/"
                + "pairingFile.plist")
        }
        return nil
    }

    // MARK: - Attach / prewarm

    private func prewarm() {
        guard Self.enabled else { return }
        guard ensurePayload() else {
            lcStikJITLog("prewarm skipped: no payload")
            return
        }
        guard let pairing = findPairingFile() else {
            lcStikJITLog("prewarm skipped: no pairing")
            return
        }
        lcStikJITLog("prewarm start (DDI/VPN)")
        let lock = payloadLock
        lock.lock()
        let code = runPayload(
            pid: 0, pairingPath: pairing,
            scriptBase64: "", prepareOnly: true)
        lock.unlock()
        lcStikJITLog("prewarm done code=\(code)")
    }

    /// Watchdog: session still unattached after
    /// the timeout = fall back to the original
    /// URL once. The blocked payload run, when it
    /// eventually gets the lock, sees fellBack and
    /// skips instead of attaching late to a guest
    /// StikDebug already handled (or a reused pid).
    private func watchdog(pid: Int32,
                          originalURL: String) {
        sessionLock.lock()
        guard var session = sessions[pid],
              session.attachedAt == nil,
              !session.fellBack else {
            sessionLock.unlock()
            return
        }
        session.fellBack = true
        sessions[pid] = session
        sessionLock.unlock()
        lcStikJITLog(
            "watchdog pid=\(pid) not attached in "
            + "\(Int(Self.attachWatchdogSeconds))s, "
            + "fallback to original URL "
            + "(stale session may still hold engine)")
        DispatchQueue.main.async {
            originalURL.withCString {
                lcStikJITOpenOriginalURL($0)
            }
        }
    }

    /// Manual 解除占用 (Jonny fallback button):
    /// drop every tracked session, remove attached
    /// observers, swap in a fresh engine lock so
    /// the next intercept is not blocked by a stuck
    /// session thread, clean result leftovers.
    /// The payload thread itself and its internal
    /// serial queue cannot be killed; a queued
    /// next attach runs when the stale payload
    /// session ends (guest exit / engine error).
    /// Returns how many sessions were cleared.
    @discardableResult
    func clearStuckSessions() -> Int {
        sessionLock.lock()
        let pids = Array(sessions.keys)
        sessions = [:]
        sessionLock.unlock()
        for pid in pids {
            removeAttachedObserver(pid: pid)
            endedPIDs[pid] = Date()
        }
        payloadLock = NSLock()
        cleanStaleResultFiles()
        lcStikJITLog(
            "manual clear: dropped \(pids.count) "
            + "session(s) \(pids.sorted()), "
            + "engine lock reset")
        lcSetGoLog(
            "stikjit manual clear \(pids.count) "
            + "session(s)")
        return pids.count
    }

    private func sessionFellBack(pid: Int32) -> Bool {
        sessionLock.lock()
        defer { sessionLock.unlock() }
        return sessions[pid]?.fellBack ?? true
    }

    private func attach(pid: Int32,
                        scriptBase64: String,
                        originalURL: String) {
        let startedAt = Date()
        func fallback(_ reason: String) {
            sessionLock.lock()
            let already = sessions[pid]?.fellBack
                ?? true
            if var session = sessions[pid] {
                session.fellBack = true
                sessions[pid] = session
            }
            sessionLock.unlock()
            guard !already else {
                lcStikJITLog(
                    "attach pid=\(pid) failed "
                    + "(\(reason)), already fell back, "
                    + "no second fallback")
                return
            }
            lcStikJITLog(
                "attach pid=\(pid) failed (\(reason)), "
                + "fallback to original URL")
            DispatchQueue.main.async {
                originalURL.withCString {
                    lcStikJITOpenOriginalURL($0)
                }
            }
        }
        defer {
            removeAttachedObserver(pid: pid)
            sessionLock.lock()
            let attached = sessions[pid]?.attachedAt
            sessions[pid] = nil
            endedPIDs[pid] = Date()
            let active = sessions.keys.sorted()
            sessionLock.unlock()
            lcStikJITLog(
                "session end pid=\(pid) "
                + "attached=\(attached != nil) "
                + "elapsed="
                + "\(Int(Date().timeIntervalSince(startedAt)))s"
                + " active=\(active)")
        }
        guard Self.enabled else {
            fallback("switch turned off")
            return
        }
        guard ensurePayload() else {
            fallback("payload seed failed")
            return
        }
        guard let pairing = findPairingFile() else {
            fallback("pairing file missing")
            return
        }
        observeAttached(pid: pid)
        // Fresh attempt per intercept, one retry on
        // a fast failure (stale tunnel/session state
        // from the previous guest), then fallback.
        // The payload already retries transient
        // errors internally; this covers a whole
        // run dying before attach.
        var attempt = 0
        while true {
            attempt += 1
            let waitStart = Date()
            let lock = payloadLock
            lock.lock()
            let waited = Date()
                .timeIntervalSince(waitStart)
            if sessionFellBack(pid: pid) {
                lock.unlock()
                lcStikJITLog(
                    "session pid=\(pid) attempt "
                    + "\(attempt) skipped: already "
                    + "fell back (waited "
                    + "\(Int(waited))s for engine), "
                    + "no late attach")
                return
            }
            if kill(pid, 0) != 0 && errno == ESRCH {
                lock.unlock()
                lcStikJITLog(
                    "session pid=\(pid) attempt "
                    + "\(attempt) skipped: guest "
                    + "process gone")
                return
            }
            sessionLock.lock()
            if var session = sessions[pid] {
                session.engineStarted = true
                sessions[pid] = session
            }
            sessionLock.unlock()
            lcStikJITLog(
                "session pid=\(pid) attempt \(attempt) "
                + "engine acquired (waited "
                + "\(Int(waited))s)")
            // Hard wait cap: payload may block in
            // enableJIT waiting for a BRK the guest
            // never sends (pid2056 sat 18s+ after
            // attach_response in Jonny's log). The
            // payload thread and its internal serial
            // queue cannot be killed, but abandoning
            // releases our lock, falls back, and lets
            // the next session reach the engine entry
            // instead of piling behind us. Attached
            // sessions legitimately block handling
            // guest BRKs; guest death bails early.
            let codeBox = PayloadCodeBox()
            let done = DispatchSemaphore(value: 0)
            DispatchQueue.global(qos: .userInitiated)
                .async { [weak self] in
                    codeBox.code = self?.runPayload(
                        pid: pid, pairingPath: pairing,
                        scriptBase64: scriptBase64,
                        prepareOnly: false) ?? 1
                    done.signal()
                }
            var abandoned = false
            var guestDead = false
            let waitDeadline = Date()
                .addingTimeInterval(
                    Self.attachWatchdogSeconds)
            while done.wait(timeout: .now() + 1)
                    == .timedOut {
                // Guest-death abandon only after
                // attached: pre-attach the payload
                // may still be retrying tunnel
                // reachability (Jonny log 11:19:
                // guest judged gone at 5s while
                // prepare retries continued, JIT
                // never recovered). Multitask pid
                // can also be transient.
                sessionLock.lock()
                let attachedForDeath =
                    sessions[pid]?.attachedAt != nil
                sessionLock.unlock()
                if attachedForDeath
                    && kill(pid, 0) != 0
                    && errno == ESRCH {
                    guestDead = true
                    break
                }
                sessionLock.lock()
                let attachedNow =
                    sessions[pid]?.attachedAt != nil
                sessionLock.unlock()
                if !attachedNow
                    && Date() >= waitDeadline {
                    abandoned = true
                    break
                }
            }
            if abandoned || guestDead {
                sessionLock.lock()
                if var session = sessions[pid] {
                    session.abandoned = true
                    sessions[pid] = session
                }
                sessionLock.unlock()
                lock.unlock()
                lcStikJITLog(
                    "session pid=\(pid) attempt "
                    + "\(attempt) abandoned ("
                    + (guestDead
                       ? "guest process gone"
                       : "not attached in "
                         + "\(Int(Self.attachWatchdogSeconds))s")
                    + "), engine lock released, "
                    + "late completion ignored")
                fallback(guestDead
                    ? "guest process gone"
                    : "attach timeout, "
                      + "session abandoned")
                return
            }
            let code = codeBox.code
            lock.unlock()
            sessionLock.lock()
            let wasAttached =
                sessions[pid]?.attachedAt != nil
            sessionLock.unlock()
            let elapsed = Date()
                .timeIntervalSince(startedAt)
            lcStikJITLog(
                "attach pid=\(pid) attempt \(attempt) "
                + "session ended code=\(code) "
                + "attached=\(wasAttached) "
                + "elapsed=\(Int(elapsed))s")
            if code == 0 || wasAttached {
                return
            }
            if attempt >= 2 || elapsed >= 10
                || sessionFellBack(pid: pid) {
                fallback("payload code \(code) "
                         + "after \(attempt) attempt(s)")
                return
            }
            lcStikJITLog(
                "attach pid=\(pid) retrying once "
                + "after fast failure code=\(code)")
            Thread.sleep(forTimeInterval: 2)
        }
    }

    private final class PayloadCodeBox {
        var code: Int32 = 1
    }

    private func runPayload(pid: Int32,
                            pairingPath: String,
                            scriptBase64: String,
                            prepareOnly: Bool) -> Int32 {
        guard let baseDir, let zcjitBinary else {
            return 1
        }
        let ddiDir = baseDir.appending(
            path: "DDI", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(
            at: ddiDir, withIntermediateDirectories: true)
        let resultPath = baseDir.appending(
            path: prepareOnly
                ? "result-prewarm.json"
                : "result-\(pid).json").path
        let info: NSDictionary = [
            "targetPID": NSNumber(value: pid),
            "pairingPath": pairingPath,
            "ddiDir": ddiDir.path,
            "scriptBase64": scriptBase64,
            // ZC module default forceScript=true:
            // wrapped universal script posts the
            // attached notification on vAttach.
            // False = Husk-type guests never notify
            // until session end, watchdog falls
            // back mid-session.
            "forceScript": NSNumber(value: true),
            "prepareOnly": NSNumber(value: prepareOnly),
            "resultPath": resultPath,
        ]
        guard lcStikJITSetAppInfo(info) else {
            lcStikJITLog(
                "LiveProcessHandler already exists "
                + "or registration failed, abort")
            return 1
        }
        guard let handle = dlopen(
                zcjitBinary.path, RTLD_NOW | RTLD_LOCAL)
        else {
            let err = dlerror().map {
                String(cString: $0)
            } ?? "unknown"
            lcStikJITLog("dlopen payload failed: \(err)")
            return 1
        }
        guard let sym = dlsym(handle, "ZCJITMain") else {
            lcStikJITLog("ZCJITMain symbol missing")
            return 1
        }
        typealias MainFn = @convention(c) (
            Int32, UnsafeMutableRawPointer?,
            UnsafeMutableRawPointer?,
            UnsafeMutableRawPointer?) -> Int32
        let main = unsafeBitCast(sym, to: MainFn.self)
        // Progress polling while payload blocks.
        // Incremental offset reads; spam counted and
        // summarized, never logged per line (old
        // poller re-read the whole multi-MB file
        // every 2s: 19M addon.log). Progress file
        // truncated after consuming past 256K
        // (payload writer opens/seeks-end per
        // append, external truncation is safe).
        let progressPath = resultPath + ".progress"
        let poller = DispatchSource.makeTimerSource(
            queue: DispatchQueue.global(qos: .utility))
        var seenOffset: UInt64 = 0
        var spamCount = 0
        poller.schedule(deadline: .now() + 2,
                        repeating: 2)
        poller.setEventHandler {
            guard let handle = try? FileHandle(
                    forReadingFrom: URL(
                        fileURLWithPath: progressPath))
            else { return }
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            if size < seenOffset { seenOffset = 0 }
            guard size > seenOffset else { return }
            try? handle.seek(toOffset: seenOffset)
            let data = handle.readDataToEndOfFile()
            seenOffset = size
            let text = String(decoding: data,
                              as: UTF8.self)
            for line in text.split(separator: "\n") {
                if line.contains("Handling signal")
                    || line.contains(
                        "Failed to extract registers") {
                    spamCount += 1
                    continue
                }
                if spamCount > 0 {
                    lcStikJITLog(
                        "payload: (coalesced "
                        + "\(spamCount) signal/register "
                        + "spam lines)")
                    spamCount = 0
                }
                lcStikJITLog("payload: \(line)")
            }
            if size > 256 * 1024 {
                try? Data().write(to: URL(
                    fileURLWithPath: progressPath))
                seenOffset = 0
            }
        }
        poller.resume()
        let code = main(0, nil, nil, nil)
        poller.cancel()
        if spamCount > 0 {
            lcStikJITLog(
                "payload: (coalesced \(spamCount) "
                + "signal/register spam lines, end)")
        }
        // Result summary only, no raw JSON dump.
        if let data = try? Data(contentsOf: URL(
                fileURLWithPath: resultPath)),
           let obj = try? JSONSerialization
                .jsonObject(with: data)
                as? [String: Any] {
            let logs = obj["logs"] as? [Any]
            let err = String(describing:
                obj["error"] ?? "")
            lcStikJITLog(
                "payload result: success="
                + "\(obj["success"] ?? "?") stage="
                + "\(obj["stage"] ?? "?") error="
                + "\(err.prefix(160)) logs="
                + "\(logs?.count ?? 0) lines")
        }
        // Tidy folder: no result/progress leftovers.
        try? FileManager.default.removeItem(
            atPath: progressPath)
        try? FileManager.default.removeItem(
            atPath: resultPath)
        return code
    }

    // MARK: - Attached notification

    private func attachedName(pid: Int32)
        -> CFNotificationName {
        CFNotificationName(
            "app.reiko.zcontainer.jitbuiltin.attached."
            + "\(pid)" as CFString)
    }

    private func observeAttached(pid: Int32) {
        // Remove any stale observer for this pid
        // first (pid reuse / previous session), so
        // exactly one observer exists per session.
        removeAttachedObserver(pid: pid)
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, name, _, _ in
                guard let observer, let name else {
                    return
                }
                let plugin = Unmanaged<LCSetGoStikJIT>
                    .fromOpaque(observer)
                    .takeUnretainedValue()
                let raw = name.rawValue as String
                if let pid = Int32(
                        raw.split(separator: ".").last
                        ?? "") {
                    plugin.markAttached(pid: pid)
                }
            },
            attachedName(pid: pid).rawValue, nil,
            .deliverImmediately)
    }

    private func removeAttachedObserver(pid: Int32) {
        CFNotificationCenterRemoveObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            attachedName(pid: pid), nil)
    }

    private func markAttached(pid: Int32) {
        sessionLock.lock()
        guard var session = sessions[pid] else {
            sessionLock.unlock()
            lcStikJITLog(
                "attached pid=\(pid) with no tracked "
                + "session (stale notification)")
            return
        }
        let first = session.attachedAt == nil
        if first {
            session.attachedAt = Date()
            sessions[pid] = session
        }
        let elapsed = Date()
            .timeIntervalSince(session.startedAt)
        let fellBack = session.fellBack
        sessionLock.unlock()
        lcStikJITLog(
            "attached pid=\(pid) "
            + "after \(Int(elapsed))s"
            + (first ? "" : " (repeat)")
            + (fellBack
                ? " (late, after watchdog fallback)"
                : ""))
    }
}

// MARK: - Panel pairing import picker (1.27.0)

extension LCSetGoPanelViewController:
    UIDocumentPickerDelegate {
    func importPairingTapped() {
        let types: [UTType] = [
            UTType(filenameExtension: "plist") ?? .data,
            .data,
        ]
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: types,
            asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }

    func documentPicker(
        _ controller: UIDocumentPickerViewController,
        didPickDocumentsAt urls: [URL]
    ) {
        guard let picked = urls.first else { return }
        defer { refreshPairingState() }
        if let error = LCSetGoStikJIT.importPairing(
            from: picked) {
            showStikJITAlert(
                title: "导入配对文件失败",
                message: error)
        } else {
            showStikJITAlert(
                title: "配对文件已导入",
                message: "已放到 LCStikJIT 文件夹，"
                    + "打开 StikJIT 开关即可使用。")
        }
    }

    private func showStikJITAlert(title: String,
                                  message: String) {
        let alert = UIAlertController(
            title: title, message: message,
            preferredStyle: .alert)
        alert.addAction(
            UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
    }
}
