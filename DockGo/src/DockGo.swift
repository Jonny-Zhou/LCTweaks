import UIKit
import Foundation
import ObjectiveC

// DockGo 1.0.3 — LC multitask reskin plugin (UIAddOn, host process).
// G+F: edge handle -> expanded glass bar of running apps.
// 1.0.3 emergency: hideOfficial defaults OFF (1.0.2 swizzle exchanged
// IMPs across classes, so the host instance had no dockgo_ selector
// and layout calls crashed LC in a loop). Swizzle now adds the method
// to the host class first and exchanges within that class, validated
// step by step; every host-touching step runs under ObjC @try and
// poll logs each step. Fail-open everywhere.
// Double-tap intentionally unassigned (future background cards).

private func dgLog(_ message: String) {
    let fm = FileManager.default
    guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let dir = docs.appendingPathComponent("DockGo", isDirectory: true)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let url = dir.appendingPathComponent("dockgo.log")
    let line = "\(Date()) \(message)\n"
    if let h = try? FileHandle(forWritingTo: url) {
        h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
    } else { try? Data(line.utf8).write(to: url) }
}

// MARK: - Settings

final class DockGoSettings {
    static let shared = DockGoSettings()
    private let d = UserDefaults.standard
    var onRight: Bool { get { d.object(forKey: "dockgo.onRight") as? Bool ?? true }
                        set { d.set(newValue, forKey: "dockgo.onRight") } }
    var collapseSeconds: Double { get { let v = d.double(forKey: "dockgo.collapseSeconds"); return v > 0 ? v : 5 }
                                  set { d.set(newValue, forKey: "dockgo.collapseSeconds") } }
    var opacity: Double { get { let v = d.double(forKey: "dockgo.opacity"); return v > 0 ? v : 0.85 }
                          set { d.set(newValue, forKey: "dockgo.opacity") } }
    var expandUp: Bool { get { d.bool(forKey: "dockgo.expandUp") }
                         set { d.set(newValue, forKey: "dockgo.expandUp") } }
    var showCount: Bool { get { d.object(forKey: "dockgo.showCount") as? Bool ?? true }
                          set { d.set(newValue, forKey: "dockgo.showCount") } }
    // 1.0.3: default OFF, and force-reset any persisted true from
    // 1.0.2 once, so a crash-looping install recovers by upgrading.
    var hideOfficial: Bool {
        get {
            if d.integer(forKey: "dockgo.hideOfficialGate") < 3 {
                d.set(3, forKey: "dockgo.hideOfficialGate")
                d.set(false, forKey: "dockgo.hideOfficial")
                return false
            }
            return d.object(forKey: "dockgo.hideOfficial") as? Bool ?? false
        }
        set { d.set(newValue, forKey: "dockgo.hideOfficial") }
    }
    var shakeHide: Bool { get { d.object(forKey: "dockgo.shakeHide") as? Bool ?? true }
                          set { d.set(newValue, forKey: "dockgo.shakeHide") } }
    var handleY: Double { get { let v = d.double(forKey: "dockgo.handleY"); return v > 0 ? v : 0.5 }
                          set { d.set(newValue, forKey: "dockgo.handleY") } }
}

// MARK: - Host reflection helpers (never linked, all gated)

@_silgen_name("DockGoSafeValueForKey")
private func dockGoSafeValueForKey(_ obj: AnyObject, _ key: NSString) -> AnyObject?
@_silgen_name("DockGoSafeSetValue")
private func dockGoSafeSetValue(_ obj: AnyObject, _ value: AnyObject?, _ key: NSString)
@_silgen_name("DockGoSafePerform")
private func dockGoSafePerform(_ obj: AnyObject, _ sel: Selector) -> AnyObject?
@_silgen_name("DockGoRunSafely")
private func dockGoRunSafely(_ block: @escaping @convention(block) () -> Void) -> NSString?

/// Run a host-touching step under ObjC @try; log exception, never crash.
@discardableResult
private func safely(_ label: String, _ body: @escaping () -> Void) -> Bool {
    if let err = dockGoRunSafely(body) {
        dgLog("safe step '\(label)' exception: \(err)")
        return false
    }
    return true
}

private func kvcBool(_ obj: AnyObject, _ key: String) -> Bool? {
    let v = kvc(obj, key)
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    return nil
}

private func kvc(_ obj: AnyObject, _ key: String) -> Any? {
    guard obj.responds(to: Selector(key)) else { return nil }
    return dockGoSafeValueForKey(obj, key as NSString)
}
private func kvcString(_ obj: AnyObject, _ keyPath: String) -> String? {
    var cur: AnyObject = obj
    for key in keyPath.split(separator: ".").map(String.init) {
        guard let next = kvc(cur, key) as AnyObject? else { return nil }
        cur = next
    }
    return cur as? String
}
private func call(_ obj: AnyObject, _ selectorName: String) {
    let sel = Selector(selectorName)
    if obj.responds(to: sel) { _ = dockGoSafePerform(obj, sel) }
}

struct RunningApp {
    let vc: UIViewController          // DecoratedAppSceneViewController
    let bundleId: String
    let name: String
    let icon: UIImage?
    var isVisible: Bool {
        vc.isViewLoaded && !vc.view.isHidden && vc.view.alpha > 0.1
    }
}

private func hostWindows() -> [UIWindow] {
    UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap { $0.windows }
        .filter { !($0 is DockGoWindow) }
}

private func decoratedVCs() -> [UIViewController] {
    // VC hierarchy only. Never walk guest view trees (remote views,
    // deep recursion every poll -> crash when an app opens).
    var found: [UIViewController] = []
    var seen = Set<ObjectIdentifier>()
    func walk(_ vc: UIViewController, depth: Int) {
        guard depth < 50, !seen.contains(ObjectIdentifier(vc)) else { return }
        seen.insert(ObjectIdentifier(vc))
        if String(describing: type(of: vc)) == "DecoratedAppSceneViewController" {
            found.append(vc)
        }
        vc.children.forEach { walk($0, depth: depth + 1) }
        if let presented = vc.presentedViewController { walk(presented, depth: depth + 1) }
    }
    for win in hostWindows() {
        if let root = win.rootViewController { walk(root, depth: 0) }
    }
    return found
}

private var modelsCache: [AnyObject] = []
private var modelsCacheAt = Date.distantPast
private func hostModels() -> [AnyObject] {
    if Date().timeIntervalSince(modelsCacheAt) < 30, !modelsCache.isEmpty { return modelsCache }
    guard let cls = NSClassFromString("LCUITweakHelper") as? NSObject.Type else { return [] }
    var models: [AnyObject] = []
    for name in ["apps", "hiddenApps"] {
        let sel = Selector(name)
        if cls.responds(to: sel),
           let value = dockGoSafePerform(cls, sel) as? [AnyObject] {
            models += value
        }
    }
    modelsCache = models; modelsCacheAt = Date()
    return models
}

private func iconForBundlePath(_ path: String?) -> UIImage? {
    guard let path else { return nil }
    let fm = FileManager.default
    // Prefer largest AppIcon png in bundle root.
    if let files = try? fm.contentsOfDirectory(atPath: path) {
        let icons = files.filter { $0.lowercased().hasPrefix("appicon") && $0.hasSuffix(".png") }
            .sorted { $0.count > $1.count }
        for f in icons {
            if let img = UIImage(contentsOfFile: (path as NSString).appendingPathComponent(f)) {
                return img
            }
        }
    }
    return nil
}

private func modelInfo(bundleId: String) -> (name: String, icon: UIImage?)? {
    for model in hostModels() {
        let bid = kvcString(model, "appInfo.bundleIdentifier") ?? kvcString(model, "bundleIdentifier")
        if bid == bundleId {
            let name = kvcString(model, "appInfo.displayName") ?? bundleId
            let path = kvcString(model, "appInfo.bundlePath")
            return (name, iconForBundlePath(path))
        }
    }
    return nil
}

private func runningApps() -> [RunningApp] {
    decoratedVCs().compactMap { vc in
        guard let sceneVC = kvc(vc, "appSceneVC") as AnyObject?,
              let bid = kvcString(sceneVC, "bundleId") else { return nil }
        let info = modelInfo(bundleId: bid)
        return RunningApp(vc: vc, bundleId: bid,
                          name: info?.name ?? bid, icon: info?.icon)
    }
}

// MARK: - Official bar/dock hiding (fail-open swizzle + poll)

private var swizzled = false
private func installSwizzle() {
    guard !swizzled else { dgLog("swizzle already installed"); return }
    // Validate every piece before touching the host class. The
    // replacement method MUST be added to the host class first and
    // exchanged within that class: exchanging IMPs across classes
    // (1.0.0-1.0.2) left host instances without the dockgo_ selector,
    // so the recursive original call crashed LC.
    guard let cls = NSClassFromString("DecoratedAppSceneViewController") else {
        dgLog("swizzle skipped: host class missing"); return
    }
    let origSel = Selector("updateVerticalConstraints")
    let newSel = Selector("dockgo_updateVerticalConstraints")
    guard let original = class_getInstanceMethod(cls, origSel) else {
        dgLog("swizzle skipped: updateVerticalConstraints missing"); return
    }
    guard let replacement = class_getInstanceMethod(DockGoSwizzle.self, newSel) else {
        dgLog("swizzle skipped: replacement method missing"); return
    }
    let added = class_addMethod(cls, newSel,
                                method_getImplementation(replacement),
                                method_getTypeEncoding(replacement))
    dgLog("swizzle class_addMethod dockgo_ -> \(added)")
    guard let addedMethod = class_getInstanceMethod(cls, newSel) else {
        dgLog("swizzle skipped: dockgo_ not on host class after add"); return
    }
    guard cls.instancesRespond(to: newSel), cls.instancesRespond(to: origSel) else {
        dgLog("swizzle skipped: host instances do not respond to both selectors"); return
    }
    method_exchangeImplementations(original, addedMethod)
    // Post-check: both selectors still resolve on the host class.
    guard class_getInstanceMethod(cls, origSel) != nil,
          class_getInstanceMethod(cls, newSel) != nil else {
        dgLog("swizzle post-check failed"); return
    }
    swizzled = true
    dgLog("swizzle installed on updateVerticalConstraints (same-class exchange)")
}

final class DockGoSwizzle: NSObject {
    @objc func dockgo_updateVerticalConstraints() {
        // After same-class exchange this selector holds the original
        // implementation on the host class.
        safely("swizzle original") { self.dockgo_updateVerticalConstraints() }
        safely("swizzle hide navBar") {
            let vc = unsafeBitCast(self, to: UIViewController.self)
            guard DockGoSettings.shared.hideOfficial,
                  kvcBool(vc, "isMaximized") == true,
                  let navBar = kvc(vc, "navigationBar") as? UIView else { return }
            navBar.isHidden = true
            navBar.alpha = 0
            for constraint in navBar.constraints where constraint.firstAttribute == .height {
                constraint.constant = 0
            }
        }
    }
}

private var originalHideCollapsedDock: Bool?
private func appGroupDefaults() -> UserDefaults? {
    for clsName in ["LCSharedUtils", "LCUtils"] {
        if let cls = NSClassFromString(clsName) as? NSObject.Type,
           cls.responds(to: Selector("appGroupID")),
           let gid = dockGoSafePerform(cls, Selector("appGroupID")) as? String,
           let suite = UserDefaults(suiteName: gid) {
            return suite
        }
    }
    if let cls = NSClassFromString("NSUserDefaults") as? NSObject.Type,
       cls.responds(to: Selector("lcSharedDefaults")),
       let defaults = dockGoSafePerform(cls, Selector("lcSharedDefaults")) as? UserDefaults {
        return defaults
    }
    return nil
}

private func applyOfficialConfig() {
    guard let suite = appGroupDefaults() else {
        dgLog("appGroup defaults not found, config hide skipped"); return
    }
    if DockGoSettings.shared.hideOfficial {
        if originalHideCollapsedDock == nil {
            originalHideCollapsedDock = suite.object(forKey: "LCHideCollapsedDock") as? Bool ?? false
        }
        if suite.bool(forKey: "LCHideCollapsedDock") != true {
            suite.set(true, forKey: "LCHideCollapsedDock")
            dgLog("config LCHideCollapsedDock=true (was \(originalHideCollapsedDock ?? false))")
        }
    } else if let original = originalHideCollapsedDock {
        suite.set(original, forKey: "LCHideCollapsedDock")
        originalHideCollapsedDock = nil
        dgLog("config LCHideCollapsedDock restored \(original)")
    }
}

private func enforceOfficialHidden() {
    guard DockGoSettings.shared.hideOfficial else { return }
    safely("enforce config") { applyOfficialConfig() }
    // Official dock: collapse via manager (memory state, no config key).
    safely("enforce dock manager") {
        guard let cls = NSClassFromString("MultitaskDockManager") as? NSObject.Type,
              cls.responds(to: Selector("shared")),
              let manager = dockGoSafePerform(cls, Selector("shared")) else {
            dgLog("enforce: MultitaskDockManager.shared missing"); return
        }
        if kvcBool(manager, "isCollapsed") == false {
            dockGoSafeSetValue(manager, NSNumber(value: true), "isCollapsed" as NSString)
            call(manager, "notifyDockCollapseChanged")
            dgLog("official dock collapsed via manager")
        }
        if let hosting = kvc(manager, "hostingController") as AnyObject?,
           let view = kvc(hosting, "view") as? UIView, !view.isHidden {
            view.isHidden = true
            view.alpha = 0
        }
    }
    safely("enforce top bars") {
        for vc in decoratedVCs() where kvcBool(vc, "isMaximized") == true {
            call(vc, "updateVerticalConstraints")
        }
    }
}

// MARK: - Overlay window (touch passthrough)

final class DockGoWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake, DockGoSettings.shared.shakeHide {
            DockGoController.shared.toggleAllHidden()
        }
        super.motionEnded(motion, with: event)
    }
}

// MARK: - Controller

final class DockGoController: NSObject {
    static let shared = DockGoController()
    private var window: DockGoWindow?
    private var handle: UIButton!
    private var countLabel: UILabel!
    private var bar: UIVisualEffectView!
    private var barStack: UIStackView!
    private var collapseTimer: Timer?
    private var pollTimer: Timer?
    private var expanded = false
    private var allHidden = false
    private let settings = DockGoSettings.shared

    func start() {
        dgLog("controller start hideOfficial=\(settings.hideOfficial) (1.0.3 default off)")
        if settings.hideOfficial {
            safely("start installSwizzle") { installSwizzle() }
            safely("start applyOfficialConfig") { applyOfficialConfig() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            safely("setupWindow") { self.setupWindow() }
        }
        dgLog("controller started hideOfficial=\(settings.hideOfficial)")
    }

    private func setupWindow() {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.setupWindow() }
            return
        }
        let win = DockGoWindow(windowScene: scene)
        win.windowLevel = .alert + 1
        win.backgroundColor = .clear
        let root = UIViewController()
        root.view.backgroundColor = .clear
        win.rootViewController = root
        win.isHidden = false
        window = win
        buildHandle(in: root.view)
        buildBar(in: root.view)
        layoutHandle()
        if pollTimer == nil {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                self?.poll()
            }
        }
        dgLog("overlay window ready")
    }

    private func glass() -> UIVisualEffectView {
        let v = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        v.layer.cornerRadius = 18
        v.layer.cornerCurve = .continuous
        v.clipsToBounds = true
        v.alpha = CGFloat(settings.opacity)
        return v
    }

    private func buildHandle(in parent: UIView) {
        handle = UIButton(type: .custom)
        let bg = glass()
        bg.frame = CGRect(x: 0, y: 0, width: 20, height: 56)
        bg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        bg.isUserInteractionEnabled = false
        handle.addSubview(bg)
        handle.setTitle(settings.onRight ? "‹" : "›", for: .normal)
        handle.setTitleColor(.white, for: .normal)
        handle.titleLabel?.font = .systemFont(ofSize: 20, weight: .semibold)
        countLabel = UILabel()
        countLabel.font = .systemFont(ofSize: 11, weight: .bold)
        countLabel.textColor = .white
        countLabel.textAlignment = .center
        countLabel.backgroundColor = .systemBlue
        countLabel.layer.cornerRadius = 9
        countLabel.clipsToBounds = true
        countLabel.isHidden = true  // no running app -> no badge dot
        handle.addSubview(countLabel)
        handle.addTarget(self, action: #selector(handleTapped), for: .touchUpInside)
        handle.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePanned(_:))))
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPressed(_:)))
        handle.addGestureRecognizer(lp)
        parent.addSubview(handle)
    }

    private func buildBar(in parent: UIView) {
        bar = glass()
        bar.isHidden = true
        barStack = UIStackView()
        barStack.axis = .vertical
        barStack.spacing = 10
        barStack.alignment = .center
        barStack.translatesAutoresizingMaskIntoConstraints = false
        bar.contentView.addSubview(barStack)
        NSLayoutConstraint.activate([
            barStack.topAnchor.constraint(equalTo: bar.contentView.topAnchor, constant: 12),
            barStack.bottomAnchor.constraint(equalTo: bar.contentView.bottomAnchor, constant: -12),
            barStack.leadingAnchor.constraint(equalTo: bar.contentView.leadingAnchor, constant: 10),
            barStack.trailingAnchor.constraint(equalTo: bar.contentView.trailingAnchor, constant: -10),
        ])
        parent.addSubview(bar)
    }

    private func layoutHandle() {
        guard let parent = window?.rootViewController?.view, handle != nil, countLabel != nil else { return }
        let w: CGFloat = 20, h: CGFloat = 56
        let x = settings.onRight ? parent.bounds.width - w : 0
        let y = parent.bounds.height * CGFloat(settings.handleY) - h / 2
        handle.frame = CGRect(x: x, y: max(60, min(y, parent.bounds.height - h - 60)), width: w, height: h)
        handle.setTitle(settings.onRight ? "‹" : "›", for: .normal)
        countLabel.frame = CGRect(x: 1, y: 2, width: 18, height: 18)
        handle.isHidden = allHidden || expanded
    }

    private var pollCount = 0
    private func poll() {
        guard window != nil, handle != nil, countLabel != nil, bar != nil else {
            dgLog("poll skipped: overlay not ready"); return
        }
        pollCount += 1
        let n = pollCount
        // 1.0.3 emergency: every step logged + @try, so a crash
        // leaves the exact step in dockgo.log.
        dgLog("poll #\(n) begin hideOfficial=\(settings.hideOfficial)")
        safely("poll #\(n) enforce") { enforceOfficialHidden() }
        dgLog("poll #\(n) enforce done")
        var apps: [RunningApp] = []
        safely("poll #\(n) runningApps") { apps = runningApps() }
        dgLog("poll #\(n) running=\(apps.count)")
        safely("poll #\(n) badge/layout") { [self] in
            countLabel.text = "\(apps.count)"
            countLabel.isHidden = !settings.showCount || apps.isEmpty
            if window != nil, !expanded { layoutHandle() }
        }
        dgLog("poll #\(n) done")
    }

    func toggleAllHidden() {
        allHidden.toggle()
        if allHidden { collapse() }
        layoutHandle()
        dgLog("shake toggle allHidden=\(allHidden)")
    }

    // MARK: Gestures

    @objc private func handleTapped() { expand() }

    @objc private func handlePanned(_ gesture: UIPanGestureRecognizer) {
        guard let parent = window?.rootViewController?.view else { return }
        let point = gesture.location(in: parent)
        if gesture.state == .changed || gesture.state == .ended {
            settings.handleY = Double(point.y / parent.bounds.height)
            if gesture.state == .ended {
                // Snap to nearer edge.
                settings.onRight = point.x > parent.bounds.width / 2
            }
            layoutHandle()
        }
    }

    @objc private func handleLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        showSettings()
    }

    // MARK: Expand / collapse

    private func expand() {
        rebuildBar()
        expanded = true
        handle.isHidden = true
        bar.isHidden = false
        bar.alpha = 0
        layoutBar()
        UIView.animate(withDuration: 0.25) { self.bar.alpha = CGFloat(self.settings.opacity) }
        scheduleCollapse()
    }

    private func collapse() {
        collapseTimer?.invalidate()
        expanded = false
        UIView.animate(withDuration: 0.2, animations: { self.bar.alpha = 0 }) { _ in
            self.bar.isHidden = true
            self.layoutHandle()
        }
    }

    private func scheduleCollapse() {
        collapseTimer?.invalidate()
        collapseTimer = Timer.scheduledTimer(withTimeInterval: settings.collapseSeconds,
                                             repeats: false) { [weak self] _ in
            self?.collapse()
        }
    }

    private func layoutBar() {
        guard let parent = window?.rootViewController?.view else { return }
        bar.layoutIfNeeded()
        let size = barStack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        let w = size.width + 20, h = size.height + 24
        let x = settings.onRight ? parent.bounds.width - w - 6 : 6
        var y = handle.frame.midY - h / 2
        if settings.expandUp { y = handle.frame.maxY - h }
        y = max(50, min(y, parent.bounds.height - h - 40))
        bar.frame = CGRect(x: x, y: y, width: w, height: h)
    }

    private func iconButton(image: UIImage?, system: String?, action: Selector, tag: Int = 0) -> UIButton {
        let b = UIButton(type: .custom)
        b.tag = tag
        if let image {
            b.setImage(image, for: .normal)
            b.imageView?.contentMode = .scaleAspectFill
            b.layer.cornerRadius = 12
            b.clipsToBounds = true
        } else if let system {
            b.setImage(UIImage(systemName: system,
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 22)),
                       for: .normal)
            b.tintColor = .white
            b.backgroundColor = UIColor.white.withAlphaComponent(0.15)
            b.layer.cornerRadius = 12
        }
        b.widthAnchor.constraint(equalToConstant: 52).isActive = true
        b.heightAnchor.constraint(equalToConstant: 52).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private var currentApps: [RunningApp] = []

    private func rebuildBar() {
        barStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        safely("rebuildBar runningApps") { [self] in currentApps = runningApps() }
        let inApp = currentApps.contains { $0.isVisible }
        for (i, app) in currentApps.enumerated() {
            let b = iconButton(image: app.icon, system: "app.fill",
                               action: #selector(appTapped(_:)), tag: i)
            if app.isVisible {
                b.layer.borderWidth = 2
                b.layer.borderColor = UIColor.systemBlue.cgColor
            }
            barStack.addArrangedSubview(b)
        }
        if inApp {
            barStack.addArrangedSubview(
                iconButton(image: nil, system: "plus", action: #selector(plusTapped)))
        }
        let home = iconButton(image: nil, system: "house.fill", action: #selector(homeTapped))
        home.addGestureRecognizer(UILongPressGestureRecognizer(
            target: self, action: #selector(homeLongPressed(_:))))
        barStack.addArrangedSubview(home)
    }

    // MARK: Actions

    @objc private func appTapped(_ sender: UIButton) {
        guard currentApps.indices.contains(sender.tag) else { return }
        let target = currentApps[sender.tag]
        for app in currentApps where app.vc !== target.vc && app.isVisible {
            call(app.vc, "minimizeWindow")
        }
        target.vc.view.isHidden = false
        target.vc.view.alpha = 1
        target.vc.view.superview?.bringSubviewToFront(target.vc.view)
        dgLog("switch to \(target.bundleId)")
        collapse()
    }

    @objc private func homeTapped() {
        safely("home runningApps") { for app in runningApps() where app.isVisible { call(app.vc, "minimizeWindow") } }
        dgLog("home: minimize all")
        collapse()
    }

    @objc private func homeLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        safely("closeAll runningApps") { for app in runningApps() { call(app.vc, "closeWindow") } }
        dgLog("home long press: close all")
        collapse()
    }

    @objc private func plusTapped() {
        collapseTimer?.invalidate()
        showPicker()
    }

    // MARK: Picker

    private func showPicker() {
        let models = hostModels()
        let alert = UIAlertController(title: "打开应用", message: nil, preferredStyle: .actionSheet)
        for model in models {
            let name = kvcString(model, "appInfo.displayName") ?? "App"
            alert.addAction(UIAlertAction(title: name, style: .default) { [weak self] _ in
                self?.launch(model)
                self?.collapse()
            })
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
            self?.scheduleCollapse()
        })
        present(alert)
    }

    private func launch(_ model: AnyObject) {
        // LCAppModel.runFromObjectiveC(multitask:containerFolderName:
        //   bundleIdOverride:urlStr:forceJIT:completionHandler:)
        let sel = Selector("runFromObjectiveCWithMultitask:containerFolderName:bundleIdOverride:urlStr:forceJIT:completionHandler:")
        guard model.responds(to: sel) else {
            dgLog("launch selector missing on model")
            return
        }
        typealias LaunchFn = @convention(c) (AnyObject, Selector, NSNumber?, NSString?,
                                             NSString?, NSString?, NSNumber?,
                                             @escaping (NSError?) -> Void) -> Void
        let imp = model.method(for: sel)
        let fn = unsafeBitCast(imp, to: LaunchFn.self)
        fn(model, sel, NSNumber(value: true), nil, nil, nil, nil) { error in
            dgLog("launch completion error=\(String(describing: error))")
        }
    }

    // MARK: Settings panel

    private func showSettings() {
        let s = settings
        let alert = UIAlertController(title: "DockGo 设置", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(
            title: "把手位置：\(s.onRight ? "右" : "左")（点按切换）", style: .default) { [weak self] _ in
            s.onRight.toggle(); self?.layoutHandle()
        })
        for sec in [3.0, 5.0, 8.0, 15.0] {
            alert.addAction(UIAlertAction(
                title: "自动收回：\(Int(sec)) 秒\(s.collapseSeconds == sec ? " ✓" : "")",
                style: .default) { _ in s.collapseSeconds = sec })
        }
        for op in [0.6, 0.85, 1.0] {
            alert.addAction(UIAlertAction(
                title: "透明度：\(Int(op * 100))%\(abs(s.opacity - op) < 0.01 ? " ✓" : "")",
                style: .default) { [weak self] _ in
                s.opacity = op; self?.layoutHandle()
            })
        }
        alert.addAction(UIAlertAction(
            title: "展开方向：\(s.expandUp ? "向上" : "居中")（点按切换）", style: .default) { _ in
            s.expandUp.toggle()
        })
        alert.addAction(UIAlertAction(
            title: "显示运行数量：\(s.showCount ? "开" : "关")", style: .default) { [weak self] _ in
            s.showCount.toggle(); self?.poll()
        })
        alert.addAction(UIAlertAction(
            title: "隐藏官方顶栏/Dock：\(s.hideOfficial ? "开" : "关")", style: .default) { _ in
            s.hideOfficial.toggle()
            if s.hideOfficial { safely("toggle installSwizzle") { installSwizzle() } }
            safely("toggle applyOfficialConfig") { applyOfficialConfig() }
            dgLog("hideOfficial toggled \(s.hideOfficial)")
        })
        alert.addAction(UIAlertAction(
            title: "摇一摇全隐：\(s.shakeHide ? "开" : "关")", style: .default) { _ in
            s.shakeHide.toggle()
        })
        alert.addAction(UIAlertAction(title: "完成", style: .cancel))
        present(alert)
    }

    private func present(_ alert: UIAlertController) {
        guard let root = window?.rootViewController else { return }
        if let pop = alert.popoverPresentationController {
            pop.sourceView = handle
            pop.sourceRect = handle.bounds
        }
        root.present(alert, animated: true)
    }
}

@_cdecl("DockGoStart")
func dockGoStart() {
    DockGoController.shared.start()
}
