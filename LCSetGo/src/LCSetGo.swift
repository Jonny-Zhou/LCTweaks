// LCSetGo 1.0.7 — LiveContainer UIAddOn plugin.
//
// Scope (Jonny, step by step, nothing extra):
//   1. A "设置" capsule at the top-right of LC's App page only.
//   2. Scrolling the app grid down hides it; back to top (or
//      scrolling up) shows it again.
//   3. Tapping it opens a panel with version info, update info
//      and online self-update. No settings items yet.
//
// Safety (DockGo lessons): no swizzle, no keyWindow grab, no
// host view-hierarchy surgery. The capsule is a plain subview of
// the App page's own view, so other tabs and guest windows never
// see it; scrolling is observed via KVO on the grid's
// contentOffset, never hooked. Every host lookup is runtime
// checked and fails closed.
import UIKit

enum LCSetGoInfo {
    static let version = "1.0.7"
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
    /// Capsule centerY on the large-title row (scroll distance 0)
    /// and at the top button row (fully pushed up).
    ///
    /// 1.0.5 anchor: the navigation bar's own height. 1.0.3
    /// copied the large-title label's frame, but Jonny's video
    /// proved the label frame does NOT move as the title
    /// collapses — the system shrinks the bar and scales/fades
    /// the title in place, so the capsule stayed pinned under
    /// the top buttons. What truly tracks the collapse is the
    /// bar height: expanded = safeTop + 44 + largeTitle (~52),
    /// collapsed = safeTop + 44. Capsule centerY =
    /// baseCenterY - (expandedBarHeight - currentBarHeight),
    /// i.e. pushed up exactly as much as the bar shrinks.
    /// A CADisplayLink syncs every rendered frame while the
    /// App page is showing, so there is no KVO-timing lag
    /// (contentOffset fires before the bar relayouts).
    private var baseCenterY: CGFloat = 120
    private var baseSampled = false
    private var topCenterY: CGFloat = 70
    private var topDistance: CGFloat = 0
    private var expandedBarHeight: CGFloat = 0
    private var displayLink: CADisplayLink?
    private weak var appListVC: UIViewController?
    private weak var largeTitleLabelRef: UILabel?
    /// 1.0.7: capsule mounted inside the system's large-title
    /// container view. Every computed-anchor attempt (label
    /// frame 1.0.3, bar height 1.0.5, bar+alpha 1.0.6) left
    /// the capsule visibly out of step with "App" — Jonny's
    /// 1.0.6 recording shows it fading in place while the
    /// title travels up into the bar. The container is what
    /// the system itself moves/scales/fades/clips during the
    /// collapse, so a subview pinned to its right edge on the
    /// label's centerY inherits the exact trajectory for free.
    /// nil = container not found, 1.0.6 fallback path runs.
    private weak var largeTitleContainer: UIView?
    private var containerMode = false
    private var lastSyncLogTime: TimeInterval = 0
    private var lastLoggedCenterY: CGFloat = -999
    private var lastLoggedAlpha: CGFloat = -999
    private var timer: Timer?
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        lcSetGoLog("capsule controller started")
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
        // 1.0.7: prefer mounting inside the large-title
        // container; retry on every watchdog tick so a
        // container rebuilt by the system (tab switch,
        // rotation) gets the capsule back, and a container
        // that only appears after first layout upgrades the
        // fallback mount. Fail closed to the 1.0.6 path.
        if !attachToLargeTitleContainer(appList: appList) {
            containerMode = false
            if hostView !== navView || capsule?.superview !== navView {
                attach(to: appList, navView: navView)
            }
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
            equalTo: navView.topAnchor, constant: 120)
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
        baseSampled = false
        expandedBarHeight = 0
        largeTitleLabelRef = nil
        lcSetGoLog("capsule attached to navigation view")
    }

    /// Find the system's large-title container in the nav bar
    /// hierarchy: a view whose class name mentions LargeTitle
    /// (e.g. _UINavigationBarLargeTitleView) and which contains
    /// the large-title label. Fallback: the label's nearest
    /// ancestor below the nav bar itself. LC upstream confirms
    /// the setup this relies on: UIKit UINavigationController,
    /// prefersLargeTitles + largeTitleDisplayMode .always,
    /// stacked search bar hiding on scroll
    /// (LCAppListViewController.viewDidLoad).
    private func findLargeTitleContainer(
        in navBar: UINavigationBar, label: UILabel?) -> UIView? {
        var named: UIView?
        func walk(_ view: UIView) {
            for sub in view.subviews {
                if NSStringFromClass(type(of: sub)).contains("LargeTitle") {
                    if let label, sub === label || label.isDescendant(of: sub) {
                        named = sub
                        return
                    }
                    if named == nil { named = sub }
                }
                walk(sub)
                if named != nil, label == nil { return }
            }
        }
        walk(navBar)
        if let named { return named }
        // Nearest ancestor container of the label, stopping
        // below the nav bar (never mount on the bar itself).
        if let parent = label?.superview, parent !== navBar {
            return parent
        }
        return nil
    }

    /// Mount the capsule inside the large-title container,
    /// right-aligned on the label's centerY. The system then
    /// moves/scales/fades/clips it together with "App" — no
    /// trajectory math. Returns false (fail closed) when no
    /// container/label is found; caller runs the 1.0.6 path.
    @discardableResult
    private func attachToLargeTitleContainer(appList: UIViewController) -> Bool {
        guard let navBar = appList.navigationController?.navigationBar,
              let label = largeTitleLabel(in: navBar),
              let container = findLargeTitleContainer(in: navBar, label: label),
              container.window != nil else {
            return false
        }
        if containerMode, capsule?.superview === container {
            capsule?.isHidden = false
            return true
        }
        capsule?.removeFromSuperview()
        let capsule = makeCapsule()
        capsule.translatesAutoresizingMaskIntoConstraints = false
        // The container may ship with interaction disabled
        // (title is not tappable); the capsule button needs
        // the hit-test path open. Only the container's own
        // bounds are affected — the title row, nothing else.
        let wasInteractive = container.isUserInteractionEnabled
        container.isUserInteractionEnabled = true
        container.addSubview(capsule)
        NSLayoutConstraint.activate([
            capsule.centerYAnchor.constraint(equalTo: label.centerYAnchor),
            capsule.trailingAnchor.constraint(
                equalTo: container.trailingAnchor, constant: -16),
            capsule.widthAnchor.constraint(equalToConstant: 36),
            capsule.heightAnchor.constraint(equalToConstant: 36),
        ])
        self.capsule = capsule
        largeTitleContainer = container
        containerMode = true
        capsule.alpha = 1
        capsule.isHidden = false
        capsule.transform = .identity
        lcSetGoLog("capsule mounted in large-title container "
            + "class=\(NSStringFromClass(type(of: container))) "
            + "containerFrame=\(container.frame) "
            + "containerWasInteractive=\(wasInteractive) "
            + "clipsToBounds=\(container.clipsToBounds) "
            + "labelFrame=\(label.frame)")
        return true
    }

    /// Large-title label inside the navigation bar (big bold
    /// font). 1.0.3: do NOT filter on alpha/hidden — a fading
    /// label is exactly what the capsule must track. Prefer a
    /// visible candidate when several match.
    private func largeTitleLabel(in navBar: UINavigationBar) -> UILabel? {
        if let cached = largeTitleLabelRef,
           cached.window != nil, cached.superview != nil,
           cached.font.pointSize >= 28 {
            return cached
        }
        var best: UILabel?
        var bestScore: CGFloat = -1
        func walk(_ view: UIView) {
            if let label = view as? UILabel,
               label.font.pointSize >= 28,
               !(label.text ?? "").isEmpty,
               label.bounds.height > 20 {
                let score = label.font.pointSize
                    + (label.alpha > 0.1 && !label.isHidden ? 100 : 0)
                if score > bestScore {
                    bestScore = score
                    best = label
                }
            }
            for sub in view.subviews { walk(sub) }
        }
        walk(navBar)
        largeTitleLabelRef = best
        return best
    }

    @objc private func displayTick() {
        if let scroll = observedScrollView {
            topDistance = scroll.contentOffset.y + scroll.adjustedContentInset.top
        }
        syncCapsule()
    }

    /// Search bar frame for the对照 log only (not an anchor:
    /// with hidesSearchBarWhenScrolling its frame jumps).
    private func searchBarFrame(in navBar: UINavigationBar,
                                navView: UIView) -> String {
        var found: UISearchBar?
        func walk(_ view: UIView) {
            if found != nil { return }
            if let bar = view as? UISearchBar { found = bar; return }
            for sub in view.subviews { walk(sub) }
        }
        walk(navBar)
        guard let bar = found else { return "none" }
        return "\(bar.convert(bar.bounds, to: navView))"
    }

    /// Effective on-screen alpha of a view: its own alpha times
    /// every ancestor's, 0 if any level is hidden. The large
    /// title may fade via a container, not the label itself.
    private func effectiveAlpha(of view: UIView) -> CGFloat {
        var alpha: CGFloat = 1
        var current: UIView? = view
        while let v = current {
            if v.isHidden { return 0 }
            alpha *= v.alpha
            current = v.superview
        }
        return alpha
    }

    /// Synchronous capsule sync (1.0.6: bind both — Jonny's
    /// idea), driven by CADisplayLink every rendered frame
    /// plus the watchdog refresh — no animation, no delay.
    /// Position anchor = navigation bar height shrink (1.0.5,
    /// kept). Opacity anchor = the large-title label's actual
    /// effective alpha: label fades X, capsule fades X. 1.0.5
    /// derived alpha from position and the fade pace visibly
    /// disagreed with "App". If the label is missing, or its
    /// alpha never moves deep into the collapse (system fades
    /// some other way), fall back to the 1.0.5 position alpha.
    /// The label is also sampled at rest to place the capsule
    /// exactly on the "App" row.
    private func syncCapsule() {
        // 1.0.7 container mode: the system drives position,
        // scale, alpha and clipping via the container. All
        // that remains here is touch gating (an invisible
        // capsule must not swallow taps once the title has
        // collapsed) and a throttled对照 log. If the system
        // rebuilt the container under us, the watchdog
        // refresh re-mounts; until then fail closed (hidden).
        if containerMode {
            guard let capsule, let container = largeTitleContainer,
                  capsule.superview === container,
                  container.window != nil else {
                capsule?.isHidden = true
                return
            }
            let alpha = effectiveAlpha(of: container)
            capsule.isUserInteractionEnabled = alpha > 0.5
            let now = Date().timeIntervalSince1970
            if now - lastSyncLogTime >= 0.4,
               abs(alpha - lastLoggedAlpha) >= 0.1 {
                lastSyncLogTime = now
                lastLoggedAlpha = alpha
                lcSetGoLog("capsule sync mode=container "
                    + "class=\(NSStringFromClass(type(of: container))) "
                    + "containerFrame=\(container.frame) "
                    + "capsuleFrame=\(capsule.frame) "
                    + "containerAlpha=\(String(format: "%.2f", alpha)) "
                    + "topDistance=\(Int(topDistance))")
            }
            return
        }
        guard let capsule, let navView = hostView,
              let appList = appListVC,
              let navBar = appList.navigationController?.navigationBar else { return }
        if navView.subviews.last !== capsule {
            navView.bringSubviewToFront(capsule)
        }
        let safeTop = navView.safeAreaInsets.top
        topCenterY = safeTop + 22

        let barFrame = navBar.convert(navBar.bounds, to: navView)
        let barHeight = barFrame.height

        // Sample the expanded state only at rest (|topDistance|
        // small, search drawer hidden as in Jonny's screenshot).
        // Cap both samples so a revealed search bar (stacked
        // placement adds ~56pt) cannot inflate the baseline.
        let atRest = abs(topDistance) < 4
        if atRest {
            let cappedBar = min(barHeight, safeTop + 44 + 64)
            if cappedBar > expandedBarHeight {
                expandedBarHeight = cappedBar
            }
            if let label = largeTitleLabel(in: navBar) {
                let labelY = label.convert(label.bounds, to: navView).midY
                if labelY > topCenterY + 20, labelY < safeTop + 44 + 44 {
                    baseCenterY = labelY
                    baseSampled = true
                }
            }
            if !baseSampled {
                baseCenterY = safeTop + 44 + 26
                baseSampled = true
            }
        }
        if expandedBarHeight <= 0 {
            // Attached mid-collapse: assume the standard
            // large-title expansion over the current height.
            expandedBarHeight = barHeight
                + max(baseCenterY - topCenterY, 0)
        }

        let travel = max(baseCenterY - topCenterY, 1)
        let collapse = min(max(expandedBarHeight - barHeight, 0), travel)
        // Position calibration (1.0.6, frame-measured from
        // Jonny's recording): the large title does NOT travel
        // up to the top row — it shrinks/fades almost in place
        // (visual center moves only ~1/4 of the bar shrink)
        // while the small title fades in at center. 1.0.5 moved
        // the capsule the full collapse, so it dove behind the
        // top-right button group and vanished while "App" was
        // still visible. Move only k of the collapse, staying
        // on the title row, and let label alpha do the hiding.
        let collapseCoefficient: CGFloat = 0.25
        let targetY = baseCenterY - collapse * collapseCoefficient
        // Opacity binds the large-title label (1.0.6). Fall
        // back to the 1.0.5 position-derived fade only when
        // the label is unreadable, or when collapse is nearly
        // complete yet labelAlpha still has not moved at all
        // (alpha curve logged either way for对照).
        // Fallback fade over the second half of the collapse
        // (position no longer travels to the top row, so the
        // old targetY-based fade would never trigger).
        let positionAlpha = min(max(1 - (collapse / travel - 0.5) * 2, 0), 1)
        let label = largeTitleLabel(in: navBar)
        let labelAlpha = label.map { effectiveAlpha(of: $0) }
        let alpha: CGFloat
        let alphaSource: String
        if let labelAlpha,
           !(collapse > travel * 0.85 && labelAlpha > 0.98) {
            alpha = min(max(labelAlpha, 0), 1)
            alphaSource = "label"
        } else {
            alpha = positionAlpha
            alphaSource = labelAlpha == nil ? "position-nolabel" : "position-labelstatic"
        }

        centerYConstraint?.constant = baseCenterY
        capsule.transform = CGAffineTransform(
            translationX: 0, y: targetY - baseCenterY)
        capsule.alpha = alpha
        capsule.isHidden = alpha <= 0.01
        capsule.isUserInteractionEnabled = alpha > 0.5

        // Throttled对照 log: every candidate anchor side by
        // side, so one recording + this log shows which curve
        // the capsule actually followed.
        let now = Date().timeIntervalSince1970
        if now - lastSyncLogTime >= 0.4,
           abs(targetY - lastLoggedCenterY) >= 4
            || abs(alpha - lastLoggedAlpha) >= 0.1 {
            lastSyncLogTime = now
            lastLoggedCenterY = targetY
            lastLoggedAlpha = alpha
            let labelDesc = label.map {
                "\($0.convert($0.bounds, to: navView))"
            } ?? "none"
            let labelAlphaDesc = labelAlpha.map {
                String(format: "%.2f", $0)
            } ?? "none"
            let labelScale = label.map {
                String(format: "%.2f", $0.transform.a)
            } ?? "none"
            lcSetGoLog("capsule sync anchor=barHeight+labelAlpha barFrame=\(barFrame) "
                + "expandedBar=\(Int(expandedBarHeight)) collapse=\(Int(collapse)) "
                + "collapseK=\(collapseCoefficient) labelScale=\(labelScale) "
                + "searchFrame=\(searchBarFrame(in: navBar, navView: navView)) "
                + "labelFrame=\(labelDesc) labelAlpha=\(labelAlphaDesc) "
                + "capsuleCenterY=\(Int(targetY)) "
                + "capsuleAlpha=\(String(format: "%.2f", alpha)) alphaSource=\(alphaSource) "
                + "topDistance=\(Int(topDistance)) baseCenterY=\(Int(baseCenterY))")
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

// MARK: - Panel: version + update info + online update only

final class LCSetGoPanelViewController: UIViewController {
    private let statusLabel = UILabel()
    private let notesLabel = UILabel()
    private let checkButton = UIButton(type: .system)
    private let updateButton = UIButton(type: .system)
    private var latestVersion: String?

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

        statusLabel.text = "尚未检查更新"
        statusLabel.font = .systemFont(ofSize: 15)
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0

        notesLabel.font = .systemFont(ofSize: 14)
        notesLabel.textColor = .secondaryLabel
        notesLabel.numberOfLines = 0
        notesLabel.isHidden = true

        var checkConfig = UIButton.Configuration.filled()
        checkConfig.title = "检查更新"
        checkConfig.cornerStyle = .large
        checkButton.configuration = checkConfig
        checkButton.addAction(UIAction { [weak self] _ in self?.checkForUpdate() },
                              for: .primaryActionTriggered)

        var updateConfig = UIButton.Configuration.filled()
        updateConfig.title = "立即更新"
        updateConfig.cornerStyle = .large
        updateButton.configuration = updateConfig
        updateButton.isHidden = true
        updateButton.addAction(UIAction { [weak self] _ in self?.performUpdate() },
                               for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [
            versionDetail, statusLabel, notesLabel,
            checkButton, updateButton,
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.setCustomSpacing(24, after: versionDetail)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            checkButton.heightAnchor.constraint(equalToConstant: 48),
            updateButton.heightAnchor.constraint(equalToConstant: 48),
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

    private func checkForUpdate() {
        setBusy(true, status: "正在检查更新…")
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
                let notes = object["notes"] as? String ?? ""
                latestVersion = remote
                if Self.isVersion(remote, newerThan: LCSetGoInfo.version) {
                    statusLabel.text = "发现新版 \(remote)（当前 \(LCSetGoInfo.version)）"
                    updateButton.isHidden = false
                    var config = updateButton.configuration
                    config?.title = "更新到 \(remote)"
                    updateButton.configuration = config
                } else {
                    statusLabel.text = "已是最新版 \(LCSetGoInfo.version)"
                    updateButton.isHidden = true
                }
                notesLabel.text = notes.isEmpty ? nil : "更新信息：\(notes)"
                notesLabel.isHidden = notes.isEmpty
                lcSetGoLog("update check via=\(route) remote=\(remote) current=\(LCSetGoInfo.version)")
            } catch {
                statusLabel.text = "检查更新失败：\(error.localizedDescription)"
                lcSetGoLog("update check failed: \(error.localizedDescription)")
            }
            setBusy(false)
        }
    }

    private func performUpdate() {
        let target = latestVersion ?? ""
        setBusy(true, status: "正在下载 LCSetGo \(target)…")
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
                statusLabel.text = "LCSetGo_\(target) 更新完毕，需重启LC生效"
                updateButton.isHidden = true
                presentRestartAlert(version: target)
            } catch {
                statusLabel.text = error.localizedDescription
                lcSetGoLog("self-update failed: \(error.localizedDescription)")
                setBusy(false)
            }
        }
    }

    private func presentRestartAlert(version: String) {
        let alert = UIAlertController(
            title: "LCSetGo 更新完毕",
            message: "LCSetGo_\(version) 更新完毕，立即重启将自动重新打开 LiveContainer",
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

    private func setBusy(_ busy: Bool, status: String? = nil) {
        if let status { statusLabel.text = status }
        checkButton.isEnabled = !busy
        updateButton.isEnabled = !busy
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
