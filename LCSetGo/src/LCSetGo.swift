// LCSetGo 1.6.1 — LiveContainer UIAddOn plugin.
// 1.6.1: 1.6.0 crash-looped LC at launch. Device log
// stops right after "dock hide edge gestures installed",
// before "traffic lights installed" — i.e. inside
// DockHide.apply -> findDockView -> dockViewViaManager,
// which enumerated all runtime classes and perform()ed
// "shared" on MultitaskDockManager, forcing the host
// singleton (and its VirtualWindowsHostView) into
// existence during plugin start, before the host itself
// creates it. Fix: manager route deleted outright
// (geometry locate only, never touch host singletons),
// Dock hide/fold apply deferred 2s past start, and a
// log line brackets every install step.
//
// Scope (Jonny, step by step, nothing extra):
//   1. A "设置" capsule at the top-right of LC's App page only.
//   2. Scrolling the app grid down hides it; back to top (or
//      scrolling up) shows it again.
//   3. Tapping it opens a panel with version info, update info
//      and online self-update.
//   4. 1.1.0: panel gains the first setting, "隐藏窗口栏" —
//      hide the multitask window bar (app name top-left,
//      minimize/maximize/close top-right) on every guest
//      window. Upstream already hides it when the Dock is
//      collapsed and the window maximized; vaeann's fork
//      turned that into a switch (key LCHideWindowBar). Set
//      copies upstream's updateVerticalConstraints body and
//      only changes the hide condition to that key.
//   5. 1.2.0: "隐藏 Dock" — truly hide the collapsed,
//      side-hidden Dock (LinkPass route: upstream already
//      fades it to opacity 0.01 when LCHideCollapsedDock is
//      on; LinkPass also sets the hosting view isHidden so
//      the invisible frame stops blocking edge touches).
//      Wake-up stays upstream's window-level screen-edge
//      pan gestures, which live outside the Dock view.
//   6. 1.3.0: "折叠 Dock" — LC's bottom bar is a native
//      SwiftUI TabView; iOS 26+ tabBarMinimizeBehavior
//      .onScrollDown shrinks it to a small capsule while
//      scrolling down and expands it scrolling back up
//      (LinkPass route, key lcTabBarMinimizeOnScroll).
//      Set sets the same behavior on the host
//      UITabBarController from the plugin.
//   7. 1.4.0: "红绿灯" — zContainer's top-left window
//      controls capsule, copied with its iPhone metrics
//      (open 80x32 at 12,10, dots 18 pitch 24 inset 7,
//      bright colors, glass). Shows when a guest window
//      opens / comes front, hides after 5s, a tap on the
//      clock's half of the status bar shows it again
//      (ZC route: VirtualWindowsHostView
//      handleStatusBarTapAction, leading half only, the
//      other half still scrolls the guest to top).
//      Red closes the guest window (host closeWindow);
//      yellow/green are placeholders with no action yet
//      (Jonny: 待定). Switch in the panel, default on.
//   8. 1.5.0: fix round. 隐藏多任务 Dock never fired:
//      manager state is @Published, so Mirror children are
//      Published<Bool> wrappers and `as? Bool` always
//      failed -> apply() no-oped forever. State is now
//      read via KVC (isCollapsed is @objc), Published
//      unwrapping, and view alpha/frame inference; turning
//      the switch on (or a fresh Dock showing) drives the
//      host collapse + side-hide so it takes effect at
//      once, edge-swipe wake still shows the collapsed
//      capsule, expanding stays expanded, collapsing
//      again re-hides. 折叠底部 Dock never fired either:
//      tabBarMinimizeBehavior only observes a scroll view
//      registered for the bottom edge, and LC's App page
//      is a UIKit collection nested in SwiftUI, never
//      registered. Set now registers the selected tab's
//      primary scroll view via setContentScrollView
//      forEdge:.bottom (re-asserted on tick), plus a
//      manual transform fold fallback if the system bar
//      is still full-width after a sustained scroll down.
//      Panel: one update button right of the version,
//      all states on the button, notes in the restart
//      alert, bottom button/status rows gone.
//
//   9. 1.6.0: device log killed both 1.5.0 routes —
//      manager class name carries the module prefix
//      (never found), SwiftUI resets tabBarMinimize
//      Behavior every tick, and 9 apps do not fill the
//      screen so scrolling never triggers anything.
//      隐藏快捷栏 Dock now locates the Dock view by
//      geometry (narrow strip direct window subview)
//      and hides it outright on switch-on, own edge
//      pan wakes it, collapsing re-hides. 折叠底部
//      Dock is manual: pan translation on the tab
//      view folds the bar into a Ø68 glass circle
//      with the current tab icon, swipe down or tap
//      expands.
//
// Safety (DockGo lessons): the capsule stays a plain subview
// driven by KVO, never hooked. The one hook (1.1.0) replaces
// a single host method whose body is copied verbatim from
// upstream; class/method/property lookups are all runtime
// checked and fail closed to the original implementation.
import UIKit

enum LCSetGoInfo {
    static let version = "1.6.1"
    static let buildDate = "2026-12-29"
    // 1.0.4: update check/download go through the GitHub API
    // contents endpoint first — raw.githubusercontent.com sits
    // behind a 5-minute CDN cache that ignores query strings,
    // so a fresh publish stayed invisible for minutes even
    // with the 1.0.2 timestamp bust. The API has no such cache
    // (unauthenticated limit 60/hr/IP is plenty for a manual
    // check); raw remains as fallback if the API fails.
    static let apiVersionJSONURL = URL(string:
        "https://api.github.com/repos/Jonny-Zhou/LCTweaks/contents/LCSetGo/version.json")!
    static let apiDylibURL = URL(string:
        "https://api.github.com/repos/Jonny-Zhou/LCTweaks/contents/LCSetGo/LCSetGo.dylib")!
    static let versionJSONURL = URL(string:
        "https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCSetGo/version.json")!
    static let dylibURL = URL(string:
        "https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCSetGo/LCSetGo.dylib")!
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

/// 1.6.1 crash guard: Dock hide/fold must not touch
/// host views during launch. Their apply() no-ops
/// until this deadline (start + 2s); the 0.7s tick
/// picks them up right after.
var lcSetGoDockReadyAt = Date.distantFuture

@_cdecl("LCSetGoStart")
public func lcSetGoStart() {
    DispatchQueue.main.async {
        LCSetGoCapsuleController.shared.start()
    }
}

// MARK: - Capsule on the App page

final class LCSetGoCapsuleController: NSObject {
    static let shared = LCSetGoCapsuleController()

    private var capsule: UIView?
    private weak var hostView: UIView?
    private var centerYConstraint: NSLayoutConstraint?
    private var scrollObservation: NSKeyValueObservation?
    private weak var observedScrollView: UIScrollView?
    /// 1.0.10: ONE input only — topDistance, the grid's
    /// scroll distance from rest. Jonny's device log proved
    /// every other anchor bogus: the nav bar contains NO
    /// large-title label at all (only the 17pt small title
    /// and the search label), and searchFrame jumps between
    /// (y=165,h=45) and (y=113,h=0), flipping modes and
    /// teleporting the capsule between centerY 142/137/61
    /// with alpha 1/0. topDistance is the one continuous
    /// quantity in the log: 0 at rest, 55-60 fully collapsed,
    /// negative on rubber-band pull-down.
    ///
    /// 1.0.14 simplified (Jonny: "你改成只要向上滑动就隐藏
    /// 吧"): no more simulating being pushed by the search
    /// bar. The capsule never moves — centerY stays 138 —
    /// it just fades out as soon as the grid scrolls up and
    /// fades back in on return to top.
    ///
    ///   centerY = 138
    ///   alpha   = 1 - clamp((topDistance - 8) / 24, 0, 1)
    ///
    /// 138 is the measured "App" glyph center at rest
    /// (Jonny confirmed rest position in 1.0.12). Fully
    /// hidden and untappable past topDistance 32.
    private static let baseCenterY: CGFloat = 138
    private var topDistance: CGFloat = 0
    private var displayLink: CADisplayLink?
    private weak var appListVC: UIViewController?
    private var lastSyncLogTime: TimeInterval = 0
    private var lastLoggedCenterY: CGFloat = -999
    private var lastLoggedAlpha: CGFloat = -999
    private var timer: Timer?
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        lcSetGoLog("capsule controller started")
        lcSetGoDockReadyAt = Date().addingTimeInterval(2)
        LCSetGoWindowBar.install()
        lcSetGoLog("start step windowbar done")
        LCSetGoDockHide.install()
        lcSetGoLog("start step dockhide done")
        LCSetGoTrafficLights.install()
        lcSetGoLog("start step traffic done")
        NotificationCenter.default.addObserver(
            self, selector: #selector(tabChanged),
            name: Notification.Name("LCUITabSelectionDidChangeNotification"), object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(tabChanged),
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

    private func findScrollView(in view: UIView) -> UIScrollView? {
        for sub in view.subviews {
            if let collection = sub as? UICollectionView { return collection }
        }
        for sub in view.subviews {
            if let found = findScrollView(in: sub) { return found }
        }
        return nil
    }

    private func refresh() {
        LCSetGoDockHide.apply()
        LCSetGoDockFold.apply()
        LCSetGoTrafficLights.tick()
        guard selectedTab() == "apps",
              let appList = findAppListViewController(),
              appList.isViewLoaded, appList.view.window != nil,
              let navView = appList.navigationController?.view else {
            capsule?.isHidden = true
            displayLink?.isPaused = true
            return
        }
        if displayLink == nil {
            let link = CADisplayLink(target: self,
                                     selector: #selector(displayTick))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        displayLink?.isPaused = false
        appListVC = appList
        // Capsule lives in the navigation view, driven
        // per-frame from topDistance only (see syncCapsule).
        if hostView !== navView || capsule?.superview !== navView {
            attach(to: appList, navView: navView)
        }
        if let scroll = findScrollView(in: appList.view) {
            topDistance = scroll.contentOffset.y + scroll.adjustedContentInset.top
            if scroll !== observedScrollView { observe(scroll) }
        }
        syncCapsule()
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
        let centerY = capsule.centerYAnchor.constraint(
            equalTo: navView.topAnchor, constant: Self.baseCenterY)
        centerYConstraint = centerY
        NSLayoutConstraint.activate([
            centerY,
            capsule.trailingAnchor.constraint(
                equalTo: navView.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            capsule.heightAnchor.constraint(equalToConstant: 36),
            capsule.widthAnchor.constraint(equalToConstant: 36),
        ])
        self.capsule = capsule
        hostView = navView
        lcSetGoLog("capsule attached to navigation view")
    }

    @objc private func displayTick() {
        if let scroll = observedScrollView {
            topDistance = scroll.contentOffset.y + scroll.adjustedContentInset.top
        }
        syncCapsule()
    }

    /// Synchronous capsule sync, CADisplayLink-driven.
    /// Single input: topDistance. No modes, no label, no
    /// search-bar or bar-height anchor — the device log
    /// proved all of those jump or don't exist. 1.0.14:
    /// capsule never moves, scroll up fades it out, back
    /// to top fades it in:
    ///   centerY = 138
    ///   alpha   = 1 - clamp((topDistance - 8) / 24, 0, 1)
    private func syncCapsule() {
        guard let capsule, let navView = hostView else { return }
        if navView.subviews.last !== capsule {
            navView.bringSubviewToFront(capsule)
        }
        let targetY = Self.baseCenterY
        let alpha = 1 - min(max((topDistance - 8) / 24, 0), 1)
        centerYConstraint?.constant = Self.baseCenterY
        capsule.transform = .identity
        capsule.alpha = alpha
        capsule.isHidden = alpha <= 0.01
        capsule.isUserInteractionEnabled = alpha > 0.5
        let now = Date().timeIntervalSince1970
        if now - lastSyncLogTime >= 0.4,
           abs(targetY - lastLoggedCenterY) >= 4
            || abs(alpha - lastLoggedAlpha) >= 0.1 {
            lastSyncLogTime = now
            lastLoggedCenterY = targetY
            lastLoggedAlpha = alpha
            lcSetGoLog("capsule sync topDistance=\(Int(topDistance)) "
                + "capsuleCenterY=\(Int(targetY)) "
                + "capsuleAlpha=\(String(format: "%.2f", alpha))")
        }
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

    // MARK: Scroll hide/show (KVO only, no host hooks)

    private func observe(_ scroll: UIScrollView) {
        scrollObservation?.invalidate()
        observedScrollView = scroll
        scrollObservation = scroll.observe(\.contentOffset, options: [.new]) { [weak self] scrollView, _ in
            self?.scrollMoved(scrollView)
        }
        lcSetGoLog("observing App grid scroll insetTop=\(scroll.adjustedContentInset.top)")
        scrollMoved(scroll)
    }

    private func scrollMoved(_ scroll: UIScrollView) {
        topDistance = scroll.contentOffset.y + scroll.adjustedContentInset.top
        // DisplayLink does the per-frame sync; this keeps
        // topDistance fresh between frames.
        syncCapsule()
    }

    private func openPanel() {
        guard let appList = findAppListViewController(),
              appList.presentedViewController == nil else { return }
        let panel = LCSetGoPanelViewController()
        let nav = UINavigationController(rootViewController: panel)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        appList.present(nav, animated: true)
        lcSetGoLog("panel opened")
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
        if let managerClass = NSClassFromString("MultitaskDockManager") as? NSObject.Type,
           managerClass.responds(to: Selector(("shared"))),
           let manager = managerClass.perform(Selector(("shared")))?
               .takeUnretainedValue() as? NSObject,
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


// MARK: - 隐藏快捷栏 Dock (1.2.0, fixed 1.6.0)
//
// 1.5.0 device log proved the manager route dead:
// "dock hide: manager class not found" — the host class
// is a Swift class whose runtime name carries the module
// prefix, so NSClassFromString("MultitaskDockManager")
// never matched and the whole chain no-oped.
//
// 1.6.0 locates the Dock view itself, no class names:
// upstream adds hostingController.view directly to the
// key window (MultitaskDockView.swift showDock), a
// narrow vertical strip (width = LCDockWidth, 50-110)
// hugging the left or right edge. A direct window
// subview with that geometry is the Dock. Class-name
// enumeration (any class containing "MultitaskDock")
// is tried first as a bonus; geometry is the fallback
// that does not depend on names at all. If neither
// finds it, the log dumps window subview candidates.
//
// Behavior (Jonny: 开开关即藏):
//   switch on -> Dock view isHidden at once, expanded
//     or not. Our own screen-edge pan (left/right,
//     30pt inward) wakes it; while awake it stays.
//   awake + user collapses it (height shrinks to the
//     collapsed capsule) -> hide again.
//   Dock gone (alpha 0 / removed, apps empty) -> reset
//     wake state so the next Dock starts hidden.
//   switch off -> unhide, host key restored.
enum LCSetGoDockHide {
    static let defaultsKey = "LCSetGoHideDock"

    static var hideEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var installed = false
    private static weak var dockView: UIView?
    private static var didForceHide = false
    private static var userWoke = false
    private static var awakeExpandedHeight: CGFloat = 0
    private static var lastLoggedState = ""
    private static var hostKeyEnsured = false
    private static let savedHostKey = "LCSetGoSavedLCHideCollapsedDock"
    private static let hasSavedHostKey = "LCSetGoHasSavedLCHideCollapsedDock"
    private static var edgeTarget: LCSetGoDockEdgeTarget?
    private static var gestureWindows: [ObjectIdentifier: WeakView] = [:]

    private final class WeakView {
        weak var view: UIView?
        init(_ view: UIView) { self.view = view }
    }

    static func install() {
        guard !installed else { return }
        installed = true
        if hideEnabled { ensureHostKey() }
        lcSetGoLog("dock hide installed (geometry) hide=\(hideEnabled)")
        apply()
    }

    // MARK: Locate the Dock view

    private static func findDockView() -> UIView? {
        if let dockView, dockView.window != nil,
           dockView.superview != nil {
            return dockView
        }
        // 1.6.1: NO manager route. 1.6.0 enumerated
        // classes and perform()ed "shared" on the host
        // MultitaskDockManager during plugin start,
        // forcing the singleton (and its
        // VirtualWindowsHostView) into existence before
        // the host creates it — launch crash loop.
        // Geometry only; never touch host singletons.
        // Geometry route: direct window subview, narrow
        // vertical strip at an edge.
        var candidates: [String] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows where !window.isHidden {
                let screenW = window.bounds.width
                for sub in window.subviews {
                    let f = sub.frame
                    candidates.append(
                        "\(NSStringFromClass(type(of: sub))) "
                        + "\(Int(f.minX)),\(Int(f.minY)) "
                        + "\(Int(f.width))x\(Int(f.height)) a=\(sub.alpha)")
                    guard f.width >= 40, f.width <= 120,
                          f.height >= 60,
                          f.height > f.width,
                          sub.alpha > 0.05,
                          f.minX <= 24 || f.maxX >= screenW - 24
                    else { continue }
                    // Not our own capsule/panel pieces:
                    // Dock strip sits mid-height, not top.
                    guard f.minY > 80 else { continue }
                    dockView = sub
                    lcSetGoLog("dock hide located geometry "
                        + "\(NSStringFromClass(type(of: sub))) "
                        + "frame=\(Int(f.minX)),\(Int(f.minY)) "
                        + "\(Int(f.width))x\(Int(f.height))")
                    return sub
                }
            }
        }
        logOnce("notfound on=\(hideEnabled) candidates=["
            + candidates.joined(separator: "; ") + "]")
        return nil
    }

    // MARK: Edge wake gestures

    private static func ensureEdgeGestures() {
        guard hideEnabled else { return }
        if edgeTarget == nil { edgeTarget = LCSetGoDockEdgeTarget() }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows where !window.isHidden {
                let id = ObjectIdentifier(window)
                if gestureWindows[id]?.view === window { continue }
                for edge in [UIRectEdge.left, UIRectEdge.right] {
                    let pan = UIScreenEdgePanGestureRecognizer(
                        target: edgeTarget,
                        action: #selector(LCSetGoDockEdgeTarget.edgePan(_:)))
                    pan.edges = edge
                    pan.cancelsTouchesInView = false
                    pan.delegate = edgeTarget
                    window.addGestureRecognizer(pan)
                }
                gestureWindows[id] = WeakView(window)
                lcSetGoLog("dock hide edge gestures installed")
            }
        }
    }

    static func edgeWake() {
        guard hideEnabled, didForceHide else { return }
        userWoke = true
        awakeExpandedHeight = 0
        if let dock = findDockView() {
            dock.isHidden = false
            didForceHide = false
            lcSetGoLog("dock hide wake via edge, frame="
                + "\(Int(dock.frame.width))x\(Int(dock.frame.height))")
        }
    }

    // MARK: Apply

    static func switchFlipped() {
        if hideEnabled {
            ensureHostKey()
            userWoke = false
            awakeExpandedHeight = 0
        } else {
            restoreHostKey()
            userWoke = false
            if let dock = findDockView(), didForceHide {
                dock.isHidden = false
            }
            didForceHide = false
        }
        lcSetGoLog("dock hide switch=\(hideEnabled)")
        apply()
    }

    static func apply() {
        guard Date() >= lcSetGoDockReadyAt else { return }
        ensureEdgeGestures()
        guard let dock = findDockView() else { return }
        // Dock faded out / removed (apps empty): reset so
        // the next appearance starts hidden again.
        if dock.alpha < 0.05 {
            if didForceHide { dock.isHidden = false }
            didForceHide = false
            userWoke = false
            awakeExpandedHeight = 0
            logOnce("on=\(hideEnabled) dockAlpha0")
            return
        }
        if !hideEnabled {
            if didForceHide {
                dock.isHidden = false
                didForceHide = false
            }
            logOnce("on=false frame=\(Int(dock.frame.width))x"
                + "\(Int(dock.frame.height))")
            return
        }
        if userWoke {
            // Awake: track expanded height; collapsing
            // (∨ tap shrinks height to the capsule)
            // re-hides.
            awakeExpandedHeight = max(awakeExpandedHeight,
                                      dock.frame.height)
            if awakeExpandedHeight > 130,
               dock.frame.height < 120, !dock.isHidden {
                dock.isHidden = true
                didForceHide = true
                userWoke = false
                awakeExpandedHeight = 0
                lcSetGoLog("dock hide re-hide after collapse")
            }
            logOnce("on=true woke=true hidden=\(dock.isHidden) "
                + "frame=\(Int(dock.frame.width))x"
                + "\(Int(dock.frame.height))")
            return
        }
        if !dock.isHidden {
            dock.isHidden = true
            didForceHide = true
            lcSetGoLog("dock hide hidden frame="
                + "\(Int(dock.frame.minX)),\(Int(dock.frame.minY)) "
                + "\(Int(dock.frame.width))x\(Int(dock.frame.height))")
        }
        logOnce("on=true hidden=true frame="
            + "\(Int(dock.frame.width))x\(Int(dock.frame.height))")
    }

    private static func logOnce(_ summary: String) {
        guard summary != lastLoggedState else { return }
        lastLoggedState = summary
        lcSetGoLog("dock hide apply \(summary)")
    }

    // MARK: Host key sync (unchanged from 1.5.0)

    private static func sharedDefaults() -> UserDefaults? {
        let sel = Selector(("lcSharedDefaults"))
        guard UserDefaults.responds(to: sel) else { return nil }
        return UserDefaults.perform(sel)?.takeUnretainedValue() as? UserDefaults
    }

    private static func ensureHostKey() {
        guard !hostKeyEnsured, let shared = sharedDefaults() else { return }
        hostKeyEnsured = true
        if !UserDefaults.standard.bool(forKey: hasSavedHostKey) {
            UserDefaults.standard.set(
                shared.bool(forKey: "LCHideCollapsedDock"),
                forKey: savedHostKey)
            UserDefaults.standard.set(true, forKey: hasSavedHostKey)
        }
        if !shared.bool(forKey: "LCHideCollapsedDock") {
            shared.set(true, forKey: "LCHideCollapsedDock")
            lcSetGoLog("dock hide host LCHideCollapsedDock -> on")
        }
    }

    private static func restoreHostKey() {
        hostKeyEnsured = false
        guard UserDefaults.standard.bool(forKey: hasSavedHostKey),
              let shared = sharedDefaults() else { return }
        let original = UserDefaults.standard.bool(forKey: savedHostKey)
        shared.set(original, forKey: "LCHideCollapsedDock")
        UserDefaults.standard.removeObject(forKey: savedHostKey)
        UserDefaults.standard.removeObject(forKey: hasSavedHostKey)
        lcSetGoLog("dock hide host LCHideCollapsedDock restored=\(original)")
    }
}

/// Edge-pan target/delegate for Dock wake. Simultaneous
/// with everything, never cancels touches: guest edge
/// gestures keep working, we only observe.
final class LCSetGoDockEdgeTarget: NSObject,
    UIGestureRecognizerDelegate {
    @objc func edgePan(_ pan: UIScreenEdgePanGestureRecognizer) {
        guard pan.state == .changed || pan.state == .ended,
              let view = pan.view else { return }
        let t = pan.translation(in: view)
        let inward = pan.edges.contains(.left) ? t.x : -t.x
        if inward > 30 {
            LCSetGoDockHide.edgeWake()
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool { true }
}

// MARK: - 折叠底部 Dock (1.3.0, fixed 1.6.0)
//
// 1.5.0 device log proved the system route dead twice
// over: changed=1/0 alternating every tick (SwiftUI
// resets tabBarMinimizeBehavior constantly), and the
// App page holds 9 apps — content does not fill the
// screen, topDistance maxed at 15, so no scroll amount
// ever triggers system minimize or a contentOffset
// threshold.
//
// 1.6.0 is fully manual and gesture-driven:
//   - A pan recognizer on the selected tab's view
//     (simultaneous, never cancels touches) watches
//     finger translation: swipe up > 40pt folds, swipe
//     down > 40pt unfolds. Works whether or not the
//     content can scroll.
//   - Folded: the real tab bar fades/slides away and
//     a Ø68 glass circle at bottom-left (SourceBox
//     fold shape) shows the current tab's icon. Tap
//     it or swipe down to expand.
//   - Switch off: bar restored, circle removed, pan
//     detached. System minimize property untouched.
enum LCSetGoDockFold {
    static let defaultsKey = "lcTabBarMinimizeOnScroll"

    static var foldEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var folded = false
    private static weak var tabBar: UITabBar?
    private static weak var hostView: UIView?
    private static var circle: UIButton?
    private static weak var panView: UIView?
    private static var panTarget: LCSetGoFoldPanTarget?
    private static var lastLoggedState = ""

    static func apply() {
        guard Date() >= lcSetGoDockReadyAt else { return }
        guard let controller = findTabBarControllers().first else {
            logOnce("on=\(foldEnabled) tabBarController=none")
            return
        }
        tabBar = controller.tabBar
        hostView = controller.view
        if !foldEnabled {
            if folded { setFolded(false, why: "switchOff") }
            detachPan()
            removeCircle()
            if controller.tabBar.alpha < 1 {
                controller.tabBar.alpha = 1
                controller.tabBar.transform = .identity
            }
            logOnce("on=false")
            return
        }
        attachPan(to: controller)
        if folded {
            // Keep the bar away and the circle current
            // (SwiftUI may rebuild either).
            if controller.tabBar.alpha > 0.05 {
                controller.tabBar.alpha = 0
            }
            showCircle(in: controller)
            updateCircleIcon(controller)
        }
        logOnce("on=true folded=\(folded) "
            + "barWidth=\(Int(controller.tabBar.frame.width)) "
            + "selected=\(controller.selectedIndex)")
    }

    // MARK: Pan

    private static func attachPan(to controller: UITabBarController) {
        guard let selected = controller.selectedViewController else {
            return
        }
        guard let view = selected.view else { return }
        guard panView !== view else { return }
        detachPan()
        if panTarget == nil { panTarget = LCSetGoFoldPanTarget() }
        let pan = UIPanGestureRecognizer(
            target: panTarget,
            action: #selector(LCSetGoFoldPanTarget.pan(_:)))
        pan.cancelsTouchesInView = false
        pan.delaysTouchesBegan = false
        pan.delaysTouchesEnded = false
        pan.delegate = panTarget
        view.addGestureRecognizer(pan)
        panView = view
        lcSetGoLog("dock fold pan attached to "
            + NSStringFromClass(type(of: selected)))
    }

    private static func detachPan() {
        guard let panView, let panTarget else { return }
        for recognizer in panView.gestureRecognizers ?? []
        where recognizer.delegate === panTarget {
            panView.removeGestureRecognizer(recognizer)
        }
        self.panView = nil
    }

    static func panMoved(translationY: CGFloat) {
        guard foldEnabled else { return }
        if !folded, translationY < -40 {
            setFolded(true, why: "swipeUp \(Int(translationY))")
        } else if folded, translationY > 40 {
            setFolded(false, why: "swipeDown \(Int(translationY))")
        }
    }

    // MARK: Fold state

    private static func setFolded(_ fold: Bool, why: String) {
        guard folded != fold else { return }
        folded = fold
        guard let controller = findTabBarControllers().first else {
            return
        }
        let bar = controller.tabBar
        if fold {
            showCircle(in: controller)
            updateCircleIcon(controller)
            circle?.alpha = 0
            circle?.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
            UIView.animate(withDuration: 0.32, delay: 0,
                           usingSpringWithDamping: 0.86,
                           initialSpringVelocity: 0) {
                bar.alpha = 0
                bar.transform = CGAffineTransform(
                    translationX: -bar.bounds.width / 3, y: 24)
                    .scaledBy(x: 0.4, y: 0.9)
                circle?.alpha = 1
                circle?.transform = .identity
            }
        } else {
            UIView.animate(withDuration: 0.32, delay: 0,
                           usingSpringWithDamping: 0.86,
                           initialSpringVelocity: 0) {
                bar.alpha = 1
                bar.transform = .identity
                circle?.alpha = 0
                circle?.transform = CGAffineTransform(
                    scaleX: 0.6, y: 0.6)
            } completion: { _ in
                if !folded { removeCircle() }
            }
        }
        lcSetGoLog("dock fold folded=\(fold) why=\(why)")
        lastLoggedState = ""
    }

    // MARK: Ø68 circle

    private static func showCircle(in controller: UITabBarController) {
        if let circle, circle.superview === controller.view {
            controller.view.bringSubviewToFront(circle)
            return
        }
        removeCircle()
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.layer.cornerRadius = 34
        button.clipsToBounds = true
        button.tintColor = .label
        if #available(iOS 26.0, *) {
            let glass = UIVisualEffectView(
                effect: UIGlassEffect(style: .regular))
            glass.isUserInteractionEnabled = false
            glass.translatesAutoresizingMaskIntoConstraints = false
            button.insertSubview(glass, at: 0)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(
                    equalTo: button.leadingAnchor),
                glass.trailingAnchor.constraint(
                    equalTo: button.trailingAnchor),
                glass.topAnchor.constraint(equalTo: button.topAnchor),
                glass.bottomAnchor.constraint(
                    equalTo: button.bottomAnchor),
            ])
        } else {
            button.backgroundColor = UIColor.secondarySystemBackground
                .withAlphaComponent(0.85)
        }
        button.addAction(UIAction { _ in
            setFolded(false, why: "circleTap")
        }, for: .touchUpInside)
        controller.view.addSubview(button)
        let guide = controller.view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 68),
            button.heightAnchor.constraint(equalToConstant: 68),
            button.leadingAnchor.constraint(
                equalTo: guide.leadingAnchor, constant: 16),
            button.bottomAnchor.constraint(
                equalTo: guide.bottomAnchor, constant: -8),
        ])
        circle = button
        lcSetGoLog("dock fold circle shown")
    }

    private static func updateCircleIcon(
        _ controller: UITabBarController
    ) {
        guard let circle else { return }
        let item = controller.tabBar.selectedItem
            ?? controller.tabBar.items?.first
        if let image = item?.selectedImage ?? item?.image {
            circle.setImage(image, for: .normal)
            circle.setTitle(nil, for: .normal)
        } else if let title = item?.title {
            circle.setImage(nil, for: .normal)
            circle.setTitle(String(title.prefix(1)), for: .normal)
            circle.setTitleColor(.label, for: .normal)
            circle.titleLabel?.font = .systemFont(
                ofSize: 22, weight: .semibold)
        }
    }

    private static func removeCircle() {
        circle?.removeFromSuperview()
        circle = nil
    }

    private static func logOnce(_ summary: String) {
        guard summary != lastLoggedState else { return }
        lastLoggedState = summary
        lcSetGoLog("dock fold apply \(summary)")
    }

    private static func findTabBarControllers() -> [UITabBarController] {
        var found: [UITabBarController] = []
        func search(_ vc: UIViewController) {
            if let tab = vc as? UITabBarController,
               !found.contains(where: { $0 === tab }) {
                found.append(tab)
            }
            for child in vc.children { search(child) }
            if let presented = vc.presentedViewController {
                search(presented)
            }
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if let root = window.rootViewController { search(root) }
            }
        }
        return found
    }
}

/// Pan target/delegate for bottom fold. Simultaneous
/// with scroll pans, observes translation only.
final class LCSetGoFoldPanTarget: NSObject,
    UIGestureRecognizerDelegate {
    @objc func pan(_ pan: UIPanGestureRecognizer) {
        guard pan.state == .changed, let view = pan.view else {
            return
        }
        LCSetGoDockFold.panMoved(
            translationY: pan.translation(in: view).y)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool { true }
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
// closeWindow, yellow/green are placeholders with no
// action yet (待定 — tapping one only restarts the 5s
// so red stays reachable). It shows whether or not
// 隐藏窗口栏 is on; with the bar hidden it is the close
// entry. Panel switch, default on.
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

    override init(frame: CGRect) {
        super.init(frame: frame)
        let effect: UIVisualEffect
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            effect = glass
        } else {
            effect = UIBlurEffect(style: .systemThinMaterial)
        }
        let blur = UIVisualEffectView(effect: effect)
        blur.isUserInteractionEnabled = false
        blur.layer.cornerRadius = frame.height / 2
        blur.layer.cornerCurve = .continuous
        blur.clipsToBounds = true
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        blur.frame = bounds
        addSubview(blur)

        // ZC's bright (open) colors, verbatim.
        let colors = [
            UIColor(red: 1.000, green: 0.045, blue: 0.096, alpha: 1),
            UIColor(red: 1.000, green: 0.790, blue: 0.000, alpha: 1),
            UIColor(red: 0.000, green: 0.794, blue: 0.281, alpha: 1),
        ]
        let labels = ["关闭", "黄色（待定）", "绿色（待定）"]
        for index in 0..<3 {
            let dot = UIButton(type: .custom)
            dot.tag = index
            dot.backgroundColor = colors[index]
            dot.layer.cornerCurve = .continuous
            dot.accessibilityLabel = labels[index]
            dot.addAction(UIAction { [weak self] _ in
                self?.onDot?(index)
            }, for: .primaryActionTriggered)
            addSubview(dot)
            dots.append(dot)
        }
        accessibilityLabel = "红绿灯"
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
    /// Set's own key, standard defaults, default ON
    /// (Jonny: 加不加开关都无所谓 — added so it can be
    /// turned off, on until he says otherwise).
    static let defaultsKey = "LCSetGoTrafficLights"

    static var enabled: Bool {
        UserDefaults.standard.object(forKey: defaultsKey) as? Bool ?? true
    }

    /// ZC open metrics (phone / pad), copied verbatim.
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
                      size: CGSize(width: 80, height: 32),
                      dot: 18, pitch: 24, inset: 7)
            : Metrics(origin: CGPoint(x: 10, y: 10),
                      size: CGSize(width: 116, height: 44),
                      dot: 26, pitch: 35.5, inset: 9.5)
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
        hookGuestInit()
        hookStatusBarTap()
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

    /// All guest window VCs, hosting view first (its
    /// subview order is the window stacking order).
    private static func guestWindows() -> [UIViewController] {
        var found: [UIViewController] = []
        var seen = Set<ObjectIdentifier>()
        func add(_ vc: UIViewController?) {
            guard let vc, seen.insert(ObjectIdentifier(vc)).inserted,
                  NSStringFromClass(type(of: vc))
                    == "DecoratedAppSceneViewController" else { return }
            found.append(vc)
        }
        if let managerClass = NSClassFromString("MultitaskDockManager") as? NSObject.Type,
           managerClass.responds(to: Selector(("shared"))),
           let manager = managerClass.perform(Selector(("shared")))?
               .takeUnretainedValue() as? NSObject,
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
            for window in windowScene.windows {
                if let root = window.rootViewController { collect(root) }
            }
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
                vc.viewIfLoaded?.bringSubviewToFront(capsule)
                if !state.wasVisible {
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
        if let capsule = state.capsule, capsule.superview === vc.viewIfLoaded {
            return capsule
        }
        let capsule = LCSetGoTrafficCapsule(
            frame: CGRect(origin: .zero, size: metrics.size))
        capsule.isHidden = true
        capsule.alpha = 0
        capsule.onDot = { [weak vc] index in
            guard let vc else { return }
            dotTapped(index, in: vc)
        }
        vc.viewIfLoaded?.addSubview(capsule)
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
            let originInWindow = view.convert(CGPoint.zero, to: window)
            let reachesTop = originInWindow.y < 1
                || (vc.value(forKey: "isMaximized") as? NSNumber)?.boolValue == true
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
        guard enabled, isVisible(vc) else { return }
        let id = ObjectIdentifier(vc)
        let state = states[id] ?? {
            let s = WindowState()
            s.vc = vc
            states[id] = s
            return s
        }()
        let capsule = attachIfNeeded(vc, state: state)
        place(capsule, in: vc)
        vc.viewIfLoaded?.bringSubviewToFront(capsule)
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

    private static func dotTapped(_ index: Int, in vc: UIViewController) {
        switch index {
        case 0:
            // Red: close this guest window (host method,
            // same one its own window-bar button calls).
            let sel = Selector(("closeWindow"))
            guard vc.responds(to: sel) else {
                lcSetGoLog("traffic lights red: closeWindow not found")
                return
            }
            lcSetGoLog("traffic lights red close window=\(vc.title ?? "?")")
            if let capsule = states[ObjectIdentifier(vc)]?.capsule {
                capsule.isHidden = true
                capsule.alpha = 0
            }
            _ = vc.perform(sel)
        default:
            // Yellow/green: placeholders, no action yet
            // (Jonny: 待定). Restart the 5s only.
            lcSetGoLog("traffic lights dot=\(index) placeholder, no action")
            reveal(vc, why: "placeholder")
        }
    }

    /// Panel switch flipped: off hides every capsule now,
    /// on reveals the frontmost guest.
    static func switchFlipped() {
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

// MARK: - Panel: version + settings + online update
//
// 1.5.0 (Jonny): one update button right of the version
// line carries every state (检查更新 / 检查中… / 已是最新 /
// 更新到 x.x.x / 更新中… / 失败重试); update notes live
// in the restart alert, not the panel; the bottom big
// button and status rows are gone.

final class LCSetGoPanelViewController: UIViewController {
    private let checkButton = UIButton(type: .system)
    private var latestVersion: String?
    private var latestNotes = ""
    private var hasUpdate = false
    private var busy = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "LCSetGo"
        view.backgroundColor = .systemGroupedBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .done, primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            })

        let versionDetail = UILabel()
        versionDetail.text = "版本 \(LCSetGoInfo.version)（\(LCSetGoInfo.buildDate)）\nLiveContainer 设置插件"
        versionDetail.font = .systemFont(ofSize: 15)
        versionDetail.textColor = .secondaryLabel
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

        // 1.1.0 first setting: 隐藏窗口栏. State lives in
        // standard defaults under vaeann's key; flipping it
        // re-runs the host layout on every open guest window.
        let hideBarLabel = UILabel()
        hideBarLabel.text = "隐藏窗口栏"
        hideBarLabel.font = .systemFont(ofSize: 16)
        let hideBarSwitch = UISwitch()
        hideBarSwitch.isOn = LCSetGoWindowBar.hideEnabled
        hideBarSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoWindowBar.defaultsKey)
            lcSetGoLog("hide window bar switch=\(toggle.isOn)")
            LCSetGoWindowBar.refreshOpenWindows()
        }, for: .valueChanged)
        let hideBarRow = UIStackView(arrangedSubviews: [hideBarLabel, hideBarSwitch])
        hideBarRow.axis = .horizontal
        hideBarRow.alignment = .center
        hideBarLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let hideBarNote = UILabel()
        hideBarNote.text = "打开应用时隐藏左上角名称与右上角按钮；隐藏后靠 Dock 切换、关闭应用"
        hideBarNote.font = .systemFont(ofSize: 12)
        hideBarNote.textColor = .tertiaryLabel
        hideBarNote.numberOfLines = 0

        // 1.2.0 second setting: 隐藏 Dock. Independent Set
        // key; host LCHideCollapsedDock semantics untouched.
        let hideDockLabel = UILabel()
        hideDockLabel.text = "隐藏快捷栏 Dock"
        hideDockLabel.font = .systemFont(ofSize: 16)
        let hideDockSwitch = UISwitch()
        hideDockSwitch.isOn = LCSetGoDockHide.hideEnabled
        hideDockSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoDockHide.defaultsKey)
            LCSetGoDockHide.switchFlipped()
        }, for: .valueChanged)
        let hideDockRow = UIStackView(arrangedSubviews: [hideDockLabel, hideDockSwitch])
        hideDockRow.axis = .horizontal
        hideDockRow.alignment = .center
        hideDockLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let hideDockNote = UILabel()
        hideDockNote.text = "开启后快捷栏 Dock 立即隐藏；从屏幕左/右边缘向内滑找回，点 ∨ 收起后再次隐藏"
        hideDockNote.font = .systemFont(ofSize: 12)
        hideDockNote.textColor = .tertiaryLabel
        hideDockNote.numberOfLines = 0

        // 1.3.0 third setting: 折叠 Dock. LinkPass key;
        // iOS 26+ native tab bar minimize on scroll down.
        let foldDockLabel = UILabel()
        foldDockLabel.text = "折叠底部 Dock"
        foldDockLabel.font = .systemFont(ofSize: 16)
        let foldDockSwitch = UISwitch()
        foldDockSwitch.isOn = LCSetGoDockFold.foldEnabled
        foldDockSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoDockFold.defaultsKey)
            lcSetGoLog("fold dock switch=\(toggle.isOn)")
            LCSetGoDockFold.apply()
        }, for: .valueChanged)
        let foldDockRow = UIStackView(arrangedSubviews: [foldDockLabel, foldDockSwitch])
        foldDockRow.axis = .horizontal
        foldDockRow.alignment = .center
        foldDockLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let foldDockNote = UILabel()
        foldDockNote.text = "LC 底部标签栏：上滑时折叠成左下小胶囊，下滑恢复展开"
        foldDockNote.font = .systemFont(ofSize: 12)
        foldDockNote.textColor = .tertiaryLabel
        foldDockNote.numberOfLines = 0

        // 1.4.0 fourth setting: 红绿灯. Default on;
        // red closes the guest, yellow/green pending.
        let lightsLabel = UILabel()
        lightsLabel.text = "红绿灯"
        lightsLabel.font = .systemFont(ofSize: 16)
        let lightsSwitch = UISwitch()
        lightsSwitch.isOn = LCSetGoTrafficLights.enabled
        lightsSwitch.addAction(UIAction { action in
            guard let toggle = action.sender as? UISwitch else { return }
            UserDefaults.standard.set(
                toggle.isOn, forKey: LCSetGoTrafficLights.defaultsKey)
            LCSetGoTrafficLights.switchFlipped()
        }, for: .valueChanged)
        let lightsRow = UIStackView(arrangedSubviews: [lightsLabel, lightsSwitch])
        lightsRow.axis = .horizontal
        lightsRow.alignment = .center
        lightsLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let lightsNote = UILabel()
        lightsNote.text = "打开应用时左上角显示红绿灯，5 秒后隐藏；点左上角时间再出现。红色关闭应用，黄色和绿色待定"
        lightsNote.font = .systemFont(ofSize: 12)
        lightsNote.textColor = .tertiaryLabel
        lightsNote.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [
            versionRow, hideBarRow, hideBarNote,
            hideDockRow, hideDockNote, foldDockRow, foldDockNote,
            lightsRow, lightsNote,
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.setCustomSpacing(24, after: versionRow)
        stack.setCustomSpacing(6, after: hideBarRow)
        stack.setCustomSpacing(14, after: hideBarNote)
        stack.setCustomSpacing(6, after: hideDockRow)
        stack.setCustomSpacing(14, after: hideDockNote)
        stack.setCustomSpacing(6, after: foldDockRow)
        stack.setCustomSpacing(14, after: foldDockNote)
        stack.setCustomSpacing(6, after: lightsRow)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    // MARK: Update check / install (SourceBox plugin route)

    /// GitHub raw serves a 5-minute CDN cache that ignores
    /// query strings, so the 1.0.2 timestamp bust did nothing
    /// and a fresh publish stayed invisible for minutes
    /// (Jonny, 1.0.3). 1.0.4: fetch through the GitHub API
    /// contents endpoint (no CDN cache) first, raw as fallback.
    private static func apiRequest(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github.raw+json",
                         forHTTPHeaderField: "Accept")
        request.setValue("LCSetGo/\(LCSetGoInfo.version)",
                         forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        return request
    }

    private static func freshRequest(_ url: URL) -> URLRequest {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(
            name: "t", value: String(Int(Date().timeIntervalSince1970)))]
        var request = URLRequest(url: components?.url ?? url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("LCSetGo/\(LCSetGoInfo.version)",
                         forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        return request
    }

    /// API first, raw fallback. Returns data + which route
    /// served it ("api" / "raw") for the log.
    private static func fetch(api: URL, raw: URL) async throws -> (Data, String) {
        do {
            let (data, response) = try await URLSession.shared.data(
                for: apiRequest(api))
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard status == 200, !data.isEmpty else {
                throw NSError(domain: "LCSetGo", code: status,
                              userInfo: [NSLocalizedDescriptionKey:
                                            "GitHub API 返回 \(status)"])
            }
            return (data, "api")
        } catch {
            lcSetGoLog("api fetch failed (\(error.localizedDescription)), fallback raw")
            let (data, response) = try await URLSession.shared.data(
                for: freshRequest(raw))
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard status == 200, !data.isEmpty else {
                throw NSError(domain: "LCSetGo", code: status,
                              userInfo: [NSLocalizedDescriptionKey:
                                            "服务器返回 \(status)"])
            }
            return (data, "raw")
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

    private func checkForUpdate() {
        setBusy(true, title: "检查中…")
        Task { @MainActor in
            do {
                let (data, route) = try await Self.fetch(
                    api: LCSetGoInfo.apiVersionJSONURL,
                    raw: LCSetGoInfo.versionJSONURL)
                guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let remote = object["version"] as? String else {
                    throw NSError(domain: "LCSetGo", code: -1,
                                  userInfo: [NSLocalizedDescriptionKey: "更新信息解析失败"])
                }
                latestNotes = object["notes"] as? String ?? ""
                latestVersion = remote
                hasUpdate = Self.isVersion(remote, newerThan: LCSetGoInfo.version)
                setButtonTitle(hasUpdate ? "更新到 \(remote)" : "已是最新")
                lcSetGoLog("update check via=\(route) remote=\(remote) current=\(LCSetGoInfo.version)")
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
                var (data, route) = try await Self.fetch(
                    api: LCSetGoInfo.apiDylibURL,
                    raw: LCSetGoInfo.dylibURL)
                // Stale-package guard: the target version string
                // is baked into the dylib; if the raw CDN handed
                // back the previous build, retry through the API
                // instead of installing the old version.
                func looksLikeTarget(_ blob: Data) -> Bool {
                    blob.count > 10_000
                        && blob.range(of: Data(target.utf8)) != nil
                }
                if !looksLikeTarget(data), route == "raw" {
                    lcSetGoLog("download via raw looks stale (no \(target)), retry api")
                    let (retry, retryResponse) = try await URLSession.shared.data(
                        for: Self.apiRequest(LCSetGoInfo.apiDylibURL))
                    let retryStatus = (retryResponse as? HTTPURLResponse)?.statusCode ?? -1
                    if retryStatus == 200 { data = retry; route = "api-retry" }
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
    private static func relaunchHost() {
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
