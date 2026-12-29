// LCSetGo 1.5.0 — LiveContainer UIAddOn plugin.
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
// Safety (DockGo lessons): the capsule stays a plain subview
// driven by KVO, never hooked. The one hook (1.1.0) replaces
// a single host method whose body is copied verbatim from
// upstream; class/method/property lookups are all runtime
// checked and fail closed to the original implementation.
import UIKit

enum LCSetGoInfo {
    static let version = "1.5.0"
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
        LCSetGoWindowBar.install()
        LCSetGoDockHide.install()
        LCSetGoTrafficLights.install()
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


// MARK: - 隐藏多任务 Dock (1.2.0, fixed 1.5.0)
//
// Upstream: with LCHideCollapsedDock on, a collapsed Dock
// slid to the side (isDockHidden) fades to opacity 0.01 —
// invisible, but its frame still sits at the screen edge
// swallowing touches. LinkPass's fork completes the job:
// hostingController.view.isHidden = true in that state.
// Wake-up is upstream's window-level UIScreenEdgePanGesture
// (left/right edge, threshold 30), installed on the key
// window whenever isDockHidden — outside the Dock view, so
// truly hiding the view can never strand the Dock.
//
// 1.2.0 never fired on device (Jonny, 2026-12-29): the
// manager's state is @Published, so Mirror children are
// Published<Bool> wrappers, `child.value as? Bool` always
// failed, dockState() always returned nil and apply()
// no-oped forever. It also only hid after the user had
// manually collapsed AND side-slid the Dock, so flipping
// the switch showed nothing.
//
// 1.5.0 state reading, three independent routes:
//   collapsed  — KVC (isCollapsed is @Published @objc),
//                Published-unwrap via Mirror as fallback
//   sideHidden — hook-tracked + frame inference (host
//                slides it dockHiddenOffset=50pt past the
//                edge, so frame sticks out of the screen)
//   visible    — view in hierarchy and alpha > 0.05
//                (showDock/hideDock animate alpha)
// hostingController is a plain optional; Mirror reads it.
//
// Behavior (Jonny: 开开关即生效):
//   switch on / fresh Dock shows -> drive host collapse
//     (toggleDockCollapse if expanded) + hideDockToSide,
//     then truly hide. Edge gestures get installed by
//     the host's own hideDockToSide.
//   edge-swipe wake (showDockFromHidden) -> unhide at
//     once, collapsed capsule shows; tap to expand and
//     it stays expanded (user asked for it).
//   user collapses again (toggleDockCollapse landing on
//     collapsed) or side-slides -> hide again at once.
//   switch off -> unhide + showDockFromHidden restore.
// 1.5.0 also flips the host's own LCHideCollapsedDock
// (App Group, MultitaskDockView opacity 0.01 route) on
// with the switch and restores its original value when
// the switch goes off — Jonny had it off, so even a
// collapsed side-hidden Dock stayed a 0.4 handle.
enum LCSetGoDockHide {
    /// Set's own key, standard defaults, default off.
    static let defaultsKey = "LCSetGoHideDock"

    static var hideEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var installed = false
    private static var didForceHide = false
    private static var lastLoggedState = ""
    /// Hook-tracked side-hidden; nil until a hook fires,
    /// frame inference covers the gap.
    private static var trackedSideHidden: Bool?
    /// Edge-swipe wake: user asked for the collapsed
    /// capsule, apply() must not drive it back under.
    private static var userWoke = false
    private static var hostKeyEnsured = false
    private static let savedHostKey = "LCSetGoSavedLCHideCollapsedDock"
    private static let hasSavedHostKey = "LCSetGoHasSavedLCHideCollapsedDock"

    static func install() {
        guard !installed else { return }
        installed = true
        guard let cls = NSClassFromString("MultitaskDockManager") else {
            lcSetGoLog("dock hide: manager class not found, tick-only")
            return
        }
        // Unhide synchronously when the host brings the Dock
        // back, so the edge-swipe wake has no visible lag.
        hook(cls, "showDockFromHidden") { _ in
            trackedSideHidden = false
            userWoke = true
            forceUnhide()
            scheduleApply()
        }
        hook(cls, "showDock") { _ in
            // Fresh Dock (first app opened): if the switch
            // is on, drive it straight to hidden once the
            // show animation is under way.
            if hideEnabled {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    driveToHidden(why: "showDock")
                }
            }
            scheduleApply()
        }
        hook(cls, "hideDockToSide") { _ in
            trackedSideHidden = true
            userWoke = false
            scheduleApply()
        }
        hook(cls, "toggleDockVisibility") { _ in
            // Host flips async; re-read after it lands.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                trackedSideHidden = dockState()?.sideHidden
                apply()
            }
            scheduleApply()
        }
        hook(cls, "toggleDockCollapse") { _ in
            // Host toggles async. Landing on collapsed with
            // the switch on -> side-hide + truly hide at
            // once; landing on expanded is the user asking
            // for the Dock, leave it alone.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                guard hideEnabled, let state = dockState(),
                      state.collapsed, state.visible else {
                    apply()
                    return
                }
                driveToHidden(why: "collapse")
            }
            scheduleApply()
        }
        hook(cls, "hideDock") { _ in
            // Apps empty: host fades alpha to 0. Reset our
            // forced hide after the fade so the next
            // showDock is not stranded invisible.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                forceUnhide()
            }
        }
        lcSetGoLog("dock hide hooks installed hide=\(hideEnabled)")
        // Switch left on across an update: host key sync
        // happens once per launch, not on every tick, so
        // a manual change in LC settings is not fought.
        if hideEnabled { ensureHostKey() }
    }

    /// Host App Group defaults via the same category the
    /// window-bar code uses; nil if gone (fail closed).
    private static func sharedDefaults() -> UserDefaults? {
        let sel = Selector(("lcSharedDefaults"))
        guard UserDefaults.responds(to: sel) else { return nil }
        return UserDefaults.perform(sel)?.takeUnretainedValue() as? UserDefaults
    }

    /// Switch on: turn host LCHideCollapsedDock on too,
    /// remembering its original value for restore.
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

    /// Switch off: restore host key's original value.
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

    private static func hook(_ cls: AnyClass, _ name: String,
                             after: @escaping (NSObject) -> Void) {
        let sel = Selector((name))
        guard let method = class_getInstanceMethod(cls, sel) else {
            lcSetGoLog("dock hide hook skipped: \(name) not found")
            return
        }
        let original = method_getImplementation(method)
        let block: @convention(block) (NSObject) -> Void = { obj in
            typealias Fn = @convention(c) (NSObject, Selector) -> Void
            unsafeBitCast(original, to: Fn.self)(obj, sel)
            after(obj)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }

    private static func scheduleApply() {
        // Host methods dispatch their state change async and
        // animate ~0.3s; apply right after and once settled.
        for delay in [0.05, 0.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { apply() }
        }
    }

    private static func manager() -> NSObject? {
        guard let cls = NSClassFromString("MultitaskDockManager") as? NSObject.Type,
              cls.responds(to: Selector(("shared"))) else { return nil }
        return cls.perform(Selector(("shared")))?.takeUnretainedValue() as? NSObject
    }

    /// Unwrap a @Published Bool through Mirror: the stored
    /// property is Published<Bool> (storage enum wrapping
    /// the value), never a bare Bool — the 1.2.0 bug.
    private static func publishedBool(_ value: Any, depth: Int = 0) -> Bool? {
        if let bool = value as? Bool { return bool }
        guard depth < 4 else { return nil }
        for child in Mirror(reflecting: value).children {
            if let bool = publishedBool(child.value, depth: depth + 1) {
                return bool
            }
        }
        return nil
    }

    private static func dockState() -> (view: UIView, collapsed: Bool,
                                        sideHidden: Bool, visible: Bool)? {
        guard let manager = manager() else { return nil }
        var collapsed: Bool?, sideHidden: Bool?
        var dockView: UIView?
        for child in Mirror(reflecting: manager).children {
            switch child.label?.trimmingCharacters(
                in: CharacterSet(charactersIn: "_")) {
            case "isCollapsed": collapsed = publishedBool(child.value)
            case "isDockHidden": sideHidden = publishedBool(child.value)
            case "hostingController":
                dockView = (child.value as? UIViewController)?.view
            default: break
            }
        }
        // isCollapsed is @objc: KVC is the reliable route.
        if let kvc = manager.value(forKey: "isCollapsed") as? NSNumber {
            collapsed = kvc.boolValue
        }
        guard let dockView, let collapsed else { return nil }
        let visible = dockView.superview != nil && dockView.alpha > 0.05
        if sideHidden == nil {
            // Frame inference: side-hidden slides the frame
            // ~50pt past the screen edge.
            if let screenWidth = dockView.window?.bounds.width {
                sideHidden = dockView.frame.minX < -10
                    || dockView.frame.maxX > screenWidth + 10
            } else {
                sideHidden = trackedSideHidden ?? false
            }
        }
        if let trackedSideHidden, dockView.window != nil,
           dockView.frame.width > 0 {
            // Trust the frame once settled; hooks cover the
            // animation window via scheduleApply retries.
            _ = trackedSideHidden
        }
        return (dockView, collapsed, sideHidden ?? false, visible)
    }

    /// Switch flipped on / fresh Dock / user collapsed:
    /// drive the host to collapsed + side-hidden (its own
    /// methods, so edge-wake gestures install), then hide.
    static func driveToHidden(why: String) {
        guard hideEnabled, let manager = manager(),
              let state = dockState(), state.visible else {
            // Dock may still be fading in (showDock); one
            // retry, then apply()'s self-heal covers it.
            if hideEnabled, why == "showDock" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    driveToHidden(why: "showDockRetry")
                }
            } else {
                apply()
            }
            return
        }
        userWoke = false
        if !state.collapsed {
            let sel = Selector(("toggleDockCollapse"))
            if manager.responds(to: sel) { _ = manager.perform(sel) }
        }
        if !state.sideHidden {
            let sel = Selector(("hideDockToSide"))
            if manager.responds(to: sel) { _ = manager.perform(sel) }
            trackedSideHidden = true
        }
        lcSetGoLog("dock hide drive why=\(why) collapsed=\(state.collapsed) "
            + "sideHidden=\(state.sideHidden)")
        scheduleApply()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { apply() }
    }

    /// Panel switch flipped.
    static func switchFlipped() {
        if hideEnabled {
            ensureHostKey()
            driveToHidden(why: "switchOn")
        } else {
            restoreHostKey()
            forceUnhide()
            // Restore side position if we drove it there.
            if let manager = manager() {
                let sel = Selector(("showDockFromHidden"))
                if manager.responds(to: sel) { _ = manager.perform(sel) }
            }
            trackedSideHidden = false
            scheduleApply()
        }
        lcSetGoLog("dock hide switch=\(hideEnabled)")
    }

    static func apply() {
        guard let state = dockState() else {
            logOnce("state=unavailable on=\(hideEnabled)")
            return
        }
        // Self-heal: switch on, collapsed and showing but
        // not side-hidden, and the user did not wake it —
        // a drive was missed (e.g. show animation still
        // fading in). Drive it under now.
        if hideEnabled, state.collapsed, state.visible,
           !state.sideHidden, !userWoke {
            driveToHidden(why: "apply")
            return
        }
        let shouldHide = hideEnabled && state.collapsed
            && state.sideHidden && state.visible
        if shouldHide {
            if !state.view.isHidden {
                state.view.isHidden = true
                didForceHide = true
            }
        } else if didForceHide {
            state.view.isHidden = false
            didForceHide = false
        }
        logOnce("on=\(hideEnabled) collapsed=\(state.collapsed) "
            + "sideHidden=\(state.sideHidden) visible=\(state.visible) "
            + "forced=\(didForceHide) frame=\(Int(state.view.frame.minX)),"
            + "\(Int(state.view.frame.width))")
    }

    private static func logOnce(_ summary: String) {
        guard summary != lastLoggedState else { return }
        lastLoggedState = summary
        lcSetGoLog("dock hide apply \(summary)")
    }

    private static func forceUnhide() {
        guard didForceHide, let state = dockState() else {
            didForceHide = false
            return
        }
        state.view.isHidden = false
        didForceHide = false
        lcSetGoLog("dock hide force unhide (host showing dock)")
    }
}

// MARK: - 折叠底部 Dock (1.3.0, fixed 1.5.0)
//
// LC's bottom bar is a native SwiftUI TabView. iOS 26+
// system tabBarMinimizeBehavior = .onScrollDown shrinks it
// to a small capsule at the bottom-left while scrolling
// down and expands it scrolling back up — exactly the
// SourceBox Dock fold Jonny asked for. LinkPass's fork
// wires it as a SwiftUI modifier under the key
// lcTabBarMinimizeOnScroll (standard defaults, default
// off pins .never).
//
// 1.3.0 never fired on device (Jonny, 2026-12-29): the
// minimize behavior only observes a scroll view
// registered for the tab's bottom edge. SwiftUI registers
// its own ScrollView, but LC's App page is a UIKit
// collection view nested inside SwiftUI — never
// registered, so the bar never moved. Setting the UIKit
// property alone (1.3.0) is not enough.
//
// 1.5.0: set the behavior AND register the selected
// tab's primary scroll view via
// setContentScrollView(_:forEdge:.bottom) on its owning
// view controller and the selected tab's VC chain,
// re-asserted on the 0.7s tick (SwiftUI rebuilds may
// reset either). Belt and braces: Set also watches that
// scroll view itself (KVO); if a sustained scroll down
// leaves the system bar still full-width, it folds the
// bar manually (transform shrink anchored to the leading
// edge) and expands on scroll up / back to top. If the
// system minimize works, the bar frame shrinks first and
// the manual path never engages. Switch off restores
// .never, unregisters, and removes any manual transform.
// Below iOS 26 or with no tab bar found, no-op.
enum LCSetGoDockFold {
    /// LinkPass-compatible key, standard defaults, off.
    static let defaultsKey = "lcTabBarMinimizeOnScroll"

    static var foldEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    private static var lastLoggedState = ""
    private static weak var observedScrollView: UIScrollView?
    private static var scrollObservation: NSKeyValueObservation?
    private static var lastOffsetY: CGFloat = 0
    private static var downAccum: CGFloat = 0
    private static var upAccum: CGFloat = 0
    private static weak var manualTabBar: UITabBar?
    private static var manualFolded = false
    /// VCs we registered a bottom-edge scroll view on, so
    /// switch-off can unregister exactly those.
    private static var registeredVCs: [ObjectIdentifier: WeakVC] = [:]

    private final class WeakVC {
        weak var vc: UIViewController?
        init(_ vc: UIViewController) { self.vc = vc }
    }

    static func apply() {
        guard #available(iOS 26.0, *) else { return }
        let controllers = findTabBarControllers()
        guard let controller = controllers.first else {
            logOnce("on=\(foldEnabled) tabBarController=none")
            return
        }
        let behavior: UITabBarController.MinimizeBehavior =
            foldEnabled ? .onScrollDown : .never
        var changed = 0
        for tab in controllers where tab.tabBarMinimizeBehavior != behavior {
            tab.tabBarMinimizeBehavior = behavior
            changed += 1
        }
        if foldEnabled {
            registerContentScrollView(in: controller)
            observePrimaryScrollView(in: controller)
            // System minimize took over while we were
            // manually folded: drop our transform.
            if manualFolded, controller.tabBar.frame.width < 200 {
                setManualFold(false, tabBar: controller.tabBar, why: "system")
            }
        } else {
            if manualFolded {
                setManualFold(false, tabBar: controller.tabBar, why: "switchOff")
            }
            unregisterContentScrollViews()
            stopObserving()
        }
        logOnce("on=\(foldEnabled) controllers=\(controllers.count) "
            + "class=\(NSStringFromClass(type(of: controller))) "
            + "changed=\(changed) barWidth=\(Int(controller.tabBar.frame.width)) "
            + "scroll=\(observedScrollView.map { NSStringFromClass(type(of: $0)) } ?? "none") "
            + "manual=\(manualFolded)")
    }

    // MARK: Bottom-edge scroll view registration

    /// The selected tab's primary (largest visible)
    /// scroll view.
    private static func primaryScrollView(
        in controller: UITabBarController
    ) -> UIScrollView? {
        guard let selected = controller.selectedViewController else {
            return nil
        }
        var best: UIScrollView?
        var bestArea: CGFloat = 0
        func walk(_ view: UIView) {
            if view.isHidden || view.alpha < 0.05 { return }
            if let scroll = view as? UIScrollView,
               scroll.isScrollEnabled,
               scroll.contentSize.height > scroll.bounds.height + 40 {
                let area = scroll.bounds.width * scroll.bounds.height
                if area > bestArea {
                    bestArea = area
                    best = scroll
                }
            }
            view.subviews.forEach(walk)
        }
        walk(selected.view)
        return best
    }

    private static func registerContentScrollView(
        in controller: UITabBarController
    ) {
        guard let scroll = primaryScrollView(in: controller) else { return }
        // Register on the scroll view's owning VC and up
        // the selected tab's chain — the tab bar looks for
        // the bottom-edge scroll view along that chain.
        var chain: [UIViewController] = []
        var responder: UIResponder? = scroll
        while let current = responder {
            if let vc = current as? UIViewController,
               vc !== controller {
                chain.append(vc)
            }
            if current === controller { break }
            responder = current.next
        }
        if let selected = controller.selectedViewController,
           !chain.contains(where: { $0 === selected }) {
            chain.append(selected)
        }
        for vc in chain {
            vc.setContentScrollView(scroll, for: .bottom)
            registeredVCs[ObjectIdentifier(vc)] = WeakVC(vc)
        }
    }

    private static func unregisterContentScrollViews() {
        guard !registeredVCs.isEmpty else { return }
        for weak in registeredVCs.values {
            weak.vc?.setContentScrollView(nil, for: .bottom)
        }
        registeredVCs.removeAll()
        lcSetGoLog("dock fold unregistered bottom scroll views")
    }

    // MARK: Manual fold fallback

    private static func observePrimaryScrollView(
        in controller: UITabBarController
    ) {
        guard let scroll = primaryScrollView(in: controller) else { return }
        guard scroll !== observedScrollView else { return }
        scrollObservation?.invalidate()
        observedScrollView = scroll
        lastOffsetY = scroll.contentOffset.y
        downAccum = 0
        upAccum = 0
        scrollObservation = scroll.observe(\.contentOffset, options: [.new]) {
            [weak controller] scrollView, _ in
            guard let controller else { return }
            scrollMoved(scrollView, controller: controller)
        }
        lcSetGoLog("dock fold observing \(NSStringFromClass(type(of: scroll)))")
    }

    private static func stopObserving() {
        scrollObservation?.invalidate()
        scrollObservation = nil
        observedScrollView = nil
        downAccum = 0
        upAccum = 0
    }

    /// Finger up (offset grows) folds, finger down
    /// expands, back at top always expands. Only folds
    /// manually if the system bar is still full-width —
    /// a working system minimize shrinks the frame first.
    private static func scrollMoved(
        _ scroll: UIScrollView, controller: UITabBarController
    ) {
        guard foldEnabled else { return }
        let offsetY = scroll.contentOffset.y
        let delta = offsetY - lastOffsetY
        lastOffsetY = offsetY
        let topDistance = offsetY + scroll.adjustedContentInset.top
        if topDistance < 10 {
            downAccum = 0
            upAccum = 0
            if manualFolded {
                setManualFold(false, tabBar: controller.tabBar, why: "top")
            }
            return
        }
        if delta > 0 {
            downAccum += delta
            upAccum = 0
        } else if delta < 0 {
            upAccum -= delta
            downAccum = 0
        }
        if !manualFolded, downAccum > 60, topDistance > 60,
           controller.tabBar.frame.width >= 200 {
            // Give the system a beat first: if it is going
            // to minimize, the frame shrinks within ~0.4s.
            let tabBar = controller.tabBar
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                guard foldEnabled, !manualFolded,
                      tabBar.frame.width >= 200,
                      downAccum > 60 else { return }
                setManualFold(true, tabBar: tabBar, why: "manualFallback")
            }
        } else if manualFolded, upAccum > 40 {
            setManualFold(false, tabBar: controller.tabBar, why: "scrollUp")
        }
    }

    /// Shrink the bar to a leading-edge capsule by
    /// transform (frame stays system-owned). Width
    /// target ~72pt like the SourceBox fold.
    private static func setManualFold(
        _ folded: Bool, tabBar: UITabBar, why: String
    ) {
        manualFolded = folded
        manualTabBar = tabBar
        let width = tabBar.bounds.width
        UIView.animate(withDuration: 0.35, delay: 0,
                       usingSpringWithDamping: 0.86,
                       initialSpringVelocity: 0) {
            if folded, width > 72 {
                let scale = 72 / width
                tabBar.transform = CGAffineTransform(
                    translationX: -(width / 2) * (1 - scale), y: 0)
                    .scaledBy(x: scale, y: 0.92)
            } else {
                tabBar.transform = .identity
            }
        }
        lcSetGoLog("dock fold manual=\(folded) why=\(why) "
            + "barWidth=\(Int(width))")
    }

    private static func logOnce(_ summary: String) {
        guard summary != lastLoggedState else { return }
        lastLoggedState = summary
        lcSetGoLog("dock fold apply \(summary)")
    }

    /// Every UITabBarController in every window's VC tree
    /// (SwiftUI TabView hosts one as a child of the root
    /// hosting controller). Presented chains included.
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
        hideDockLabel.text = "隐藏多任务 Dock"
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
        hideDockNote.text = "开启后多任务 Dock 自动收起、滑到边上后彻底隐藏（同时打开 LC 的隐藏折叠 Dock，关闭时恢复）；也可点 ∨ 收起触发，边缘向内滑找回，展开后保持显示"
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
