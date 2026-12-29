// LCSetGo 1.0.3 — LiveContainer UIAddOn plugin.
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
    static let version = "1.0.3"
    static let buildDate = "2026-12-29"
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
    /// and at the top button row (fully pushed up). 1.0.3: the
    /// capsule no longer derives its position from the scroll
    /// offset formula — it copies the large-title label's actual
    /// centerY and effective alpha every KVO tick, so it moves
    /// exactly like "App" being pushed up by the search bar.
    /// The offset formula only remains as a fallback for when
    /// the label cannot be found at all.
    private var baseCenterY: CGFloat = 120
    private var baseSampled = false
    private var topCenterY: CGFloat = 70
    private var topDistance: CGFloat = 0
    private weak var appListVC: UIViewController?
    private weak var largeTitleLabelRef: UILabel?
    /// Last label sighting, to extrapolate if the system hides
    /// or removes the label once fully collapsed.
    private var lastLabelCenterY: CGFloat = 0
    private var lastLabelAlpha: CGFloat = 1
    private var lastLabelTopDistance: CGFloat = 0
    private var hasLastLabel = false
    private var lastSyncLogTime: TimeInterval = 0
    private var lastLoggedCenterY: CGFloat = -999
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
            return
        }
        appListVC = appList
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
        hasLastLabel = false
        largeTitleLabelRef = nil
        lcSetGoLog("capsule attached to navigation view")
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

    /// Alpha actually rendered: own alpha times every ancestor
    /// up to (not including) the navigation controller's view,
    /// 0 if any level is hidden.
    private func effectiveAlpha(of view: UIView, upTo limit: UIView) -> CGFloat {
        if view.isHidden { return 0 }
        var alpha = view.alpha
        var current = view.superview
        while let ancestor = current, ancestor !== limit {
            if ancestor.isHidden { return 0 }
            alpha *= ancestor.alpha
            current = ancestor.superview
        }
        return alpha
    }

    /// Synchronous capsule sync (1.0.3), called from the KVO
    /// callback and the watchdog refresh — no animation, no
    /// delay: following the finger means copying the label in
    /// the same tick. Position goes through `transform` so it
    /// renders this frame without a layout pass over the whole
    /// navigation view.
    private func syncCapsule() {
        guard let capsule, let navView = hostView,
              let appList = appListVC,
              let navBar = appList.navigationController?.navigationBar else { return }
        if navView.subviews.last !== capsule {
            navView.bringSubviewToFront(capsule)
        }
        topCenterY = navView.safeAreaInsets.top + 22

        var targetY: CGFloat
        var alpha: CGFloat
        var source: String
        var labelFrameDesc = "none"

        if let label = largeTitleLabel(in: navBar) {
            // The label's real frame in nav-view coordinates,
            // transforms in the bar hierarchy included.
            let frame = label.convert(label.bounds, to: navView)
            targetY = frame.midY
            alpha = effectiveAlpha(of: label, upTo: navView)
            // Clipped by the bar itself counts as fading too.
            let barFrame = navBar.convert(navBar.bounds, to: navView)
            if frame.height > 0 {
                let visible = frame.intersection(barFrame).height
                let fraction = min(max(visible / frame.height, 0), 1)
                if fraction < 1 { alpha *= fraction }
            }
            labelFrameDesc = "\(frame)"
            lastLabelCenterY = targetY
            lastLabelAlpha = alpha
            lastLabelTopDistance = topDistance
            hasLastLabel = true
            source = "label '\(label.text ?? "")'"
            if !baseSampled || topDistance < 4 {
                baseCenterY = targetY
                baseSampled = true
            }
        } else if hasLastLabel {
            // Label hidden/removed once collapsed: continue from
            // its last position by the offset delta since then.
            targetY = lastLabelCenterY - (topDistance - lastLabelTopDistance)
            if targetY <= topCenterY {
                alpha = 0
            } else {
                alpha = lastLabelAlpha
                    * min(max((targetY - topCenterY) / 24, 0), 1)
            }
            source = "label-extrapolated"
        } else {
            // Never seen the label: 1.0.2 offset formula.
            if !baseSampled {
                baseCenterY = navView.safeAreaInsets.top + 44 + 26
                baseSampled = true
            }
            if baseCenterY < topCenterY + 20 {
                baseCenterY = topCenterY + 52
            }
            let travel = max(baseCenterY - topCenterY, 1)
            targetY = baseCenterY - min(max(topDistance, 0), travel)
            let fadeStart = travel - 24
            let fadeEnd = travel + 8
            if topDistance <= fadeStart {
                alpha = 1
            } else if topDistance >= fadeEnd {
                alpha = 0
            } else {
                alpha = 1 - (topDistance - fadeStart) / (fadeEnd - fadeStart)
            }
            source = "offset-formula"
        }

        centerYConstraint?.constant = baseCenterY
        capsule.transform = CGAffineTransform(
            translationX: 0, y: targetY - baseCenterY)
        alpha = min(max(alpha, 0), 1)
        capsule.alpha = alpha
        capsule.isHidden = alpha <= 0.01
        capsule.isUserInteractionEnabled = alpha > 0.5

        // Throttled对照 log: label frame vs capsule centerY.
        // Never file-IO every KVO tick — that would lag the
        // very following this is meant to prove.
        let now = Date().timeIntervalSince1970
        if now - lastSyncLogTime >= 0.4,
           abs(targetY - lastLoggedCenterY) >= 4 {
            lastSyncLogTime = now
            lastLoggedCenterY = targetY
            lcSetGoLog("capsule sync source=\(source) labelFrame=\(labelFrameDesc) "
                + "capsuleCenterY=\(Int(targetY)) alpha=\(String(format: "%.2f", alpha)) "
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
        // Same-tick label copy — no animation, no dispatch hop.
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

    /// GitHub raw serves a 5-minute CDN cache; a fresh publish
    /// was invisible to the update check (1.0.1). Bust it with a
    /// timestamp query and a no-cache request policy.
    private static func freshRequest(_ url: URL) -> URLRequest {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(
            name: "t", value: String(Int(Date().timeIntervalSince1970)))]
        var request = URLRequest(url: components?.url ?? url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    private func checkForUpdate() {
        setBusy(true, status: "正在检查更新…")
        Task { @MainActor in
            do {
                let (data, response) = try await URLSession.shared.data(
                    for: Self.freshRequest(LCSetGoInfo.versionJSONURL))
                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                guard status == 200,
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let remote = object["version"] as? String else {
                    throw NSError(domain: "LCSetGo", code: status,
                                  userInfo: [NSLocalizedDescriptionKey: "服务器返回 \(status)"])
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
                lcSetGoLog("update check remote=\(remote) current=\(LCSetGoInfo.version)")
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
                let (data, response) = try await URLSession.shared.data(
                    for: Self.freshRequest(LCSetGoInfo.dylibURL))
                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                guard status == 200, data.count > 10_000 else {
                    throw NSError(domain: "LCSetGo", code: status,
                                  userInfo: [NSLocalizedDescriptionKey:
                                                "插件更新下载失败：服务器返回 \(status)，请重试"])
                }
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
