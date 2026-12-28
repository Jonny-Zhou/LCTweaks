import UIKit
import Foundation
import ObjectiveC

// DockGo 1.1.2 — LC multitask reskin plugin (UIAddOn, host process).
// Rewrite following LCSwitcher 1.3.3 (studied 2026-12-29):
// - Independent overlay window, passthrough hitTest: only the
//   handle / expanded bar eat touches, everything else falls
//   through to the guest.
// - Decorated VC registry maintained by swizzled
//   viewDidAppear:/viewDidDisappear: + scene/window notifications.
//   NO periodic polling, NO view-tree walking (1.0.x crash root).
// - Switch/launch through host APIs: maximizeWindow /
//   minimizeAllWindowsWithExcept: / launchMultitaskGuestApp:
//   completionHandler: (LCUtils/LCSharedUtils) with callback.
// - Handle position = center-Y ratio + snapped edge, long-press
//   0.5s to drag (tap expands, gear in bar opens settings).
// - Every hook verified (selector + type encoding) before
//   install, degrade to no-hook on mismatch; duplicate dylib
//   load self-stops in the constructor.
// G+F spec, glass base, double-tap unassigned (future cards).

private let dgVersion = "1.1.2"

private let dgLogLock = NSLock()
private var dgLogWrites = 0
private func dgLog(_ message: String) {
    dgLogLock.lock(); defer { dgLogLock.unlock() }
    let fm = FileManager.default
    guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let dir = docs.appendingPathComponent("DockGo", isDirectory: true)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let url = dir.appendingPathComponent("dockgo.log")
    dgLogWrites += 1
    if dgLogWrites % 200 == 0,
       let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber,
       size.intValue > 1_000_000 {
        try? Data().write(to: url)
    }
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
    // 1.1.1 lifeline: hideOfficial defaults OFF and is force-reset
    // once (gate below) so upgrading escapes the 1.1.0 crash loop.
    var hideOfficial: Bool { get { d.object(forKey: "dockgo.hideOfficial") as? Bool ?? false }
                             set { d.set(newValue, forKey: "dockgo.hideOfficial") } }
    // Per-hook kill switches (isolation): registry hooks on,
    // updateVerticalConstraints off until manually enabled.
    var hookViewDidAppear: Bool { get { d.object(forKey: "dockgo.hook.viewDidAppear") as? Bool ?? true }
                                  set { d.set(newValue, forKey: "dockgo.hook.viewDidAppear") } }
    var hookViewDidDisappear: Bool { get { d.object(forKey: "dockgo.hook.viewDidDisappear") as? Bool ?? true }
                                     set { d.set(newValue, forKey: "dockgo.hook.viewDidDisappear") } }
    var hookUpdateVerticalConstraints: Bool {
        get { d.object(forKey: "dockgo.hook.updateVerticalConstraints") as? Bool ?? false }
        set { d.set(newValue, forKey: "dockgo.hook.updateVerticalConstraints") } }
    var shakeHide: Bool { get { d.object(forKey: "dockgo.shakeHide") as? Bool ?? true }
                          set { d.set(newValue, forKey: "dockgo.shakeHide") } }
    // Center-Y ratio (Switcher beadCenterYRatio), not absolute pt.
    var handleYRatio: Double { get { let v = d.double(forKey: "dockgo.handleYRatio")
                                     return (v > 0.05 && v < 0.95) ? v : 0.5 }
                               set { d.set(min(0.95, max(0.05, newValue)), forKey: "dockgo.handleYRatio") } }
}

// MARK: - Host reflection (Unmanaged pairing, see 1.0.4 note)

@_silgen_name("DockGoSafeValueForKey")
private func _dockGoSafeValueForKey(_ obj: AnyObject, _ key: NSString) -> Unmanaged<AnyObject>?
private func dockGoSafeValueForKey(_ obj: AnyObject, _ key: NSString) -> AnyObject? {
    _dockGoSafeValueForKey(obj, key)?.takeUnretainedValue()
}
@_silgen_name("DockGoSafeSetValue")
private func dockGoSafeSetValue(_ obj: AnyObject, _ value: AnyObject?, _ key: NSString)
@_silgen_name("DockGoSafePerform")
private func _dockGoSafePerform(_ obj: AnyObject, _ sel: Selector) -> Unmanaged<AnyObject>?
private func dockGoSafePerform(_ obj: AnyObject, _ sel: Selector) -> AnyObject? {
    _dockGoSafePerform(obj, sel)?.takeUnretainedValue()
}
@_silgen_name("DockGoRunSafely")
private func _dockGoRunSafely(_ block: @escaping @convention(block) () -> Void) -> Unmanaged<NSString>?

@discardableResult
private func safely(_ label: String, _ body: @escaping () -> Void) -> Bool {
    if let err = _dockGoRunSafely(body)?.takeUnretainedValue() {
        dgLog("safe step '\(label)' exception: \(err)")
        return false
    }
    return true
}

private func kvc(_ obj: AnyObject, _ key: String) -> Any? {
    guard obj is NSObject, obj.responds(to: Selector(key)) else { return nil }
    return dockGoSafeValueForKey(obj, key as NSString)
}
private func kvcBool(_ obj: AnyObject, _ key: String) -> Bool? {
    let v = kvc(obj, key)
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    return nil
}
private func kvcString(_ obj: AnyObject, _ keyPath: String) -> String? {
    var cur: AnyObject = obj
    for key in keyPath.split(separator: ".").map(String.init) {
        guard let next = kvc(cur, key) as AnyObject?, next is NSObject else { return nil }
        cur = next
    }
    guard let s = cur as? String, !s.isEmpty else { return nil }
    return s
}
@discardableResult
private func call(_ obj: AnyObject, _ selectorName: String) -> Bool {
    let sel = Selector(selectorName)
    guard obj is NSObject, obj.responds(to: sel) else {
        dgLog("call skipped: \(type(of: obj)) has no \(selectorName)")
        return false
    }
    _ = dockGoSafePerform(obj, sel)
    return true
}
private func hostClass(_ names: [String]) -> AnyClass? {
    for name in names {
        if let cls = NSClassFromString(name) {
            dgLog("host class \(name) found")
            return cls
        }
    }
    dgLog("host class missing: \(names.joined(separator: "/"))")
    return nil
}
private var decoratedClass: AnyClass? {
    hostClass(["DecoratedAppSceneViewController",
               "LiveContainerSwiftUI.DecoratedAppSceneViewController"])
}
private var dockManagerClass: NSObject.Type? {
    hostClass(["MultitaskDockManager",
               "LiveContainerSwiftUI.MultitaskDockManager"]) as? NSObject.Type
}
private func dockManager() -> AnyObject? {
    guard let cls = dockManagerClass, cls.responds(to: Selector("shared")) else { return nil }
    var m: AnyObject?
    safely("dockManager shared") { m = dockGoSafePerform(cls, Selector("shared")) }
    return m
}

// MARK: - Running app registry (notification/hook driven, no poll)

struct RunningApp {
    weak var vc: UIViewController?
    let bundleId: String
    let name: String
    let icon: UIImage?
    var isVisible: Bool {
        guard let vc, vc.isViewLoaded, let view = vc.view else { return false }
        return view.window != nil && !view.isHidden && view.alpha > 0.1
    }
}

private var modelsCache: [AnyObject] = []
private var modelsCacheAt = Date.distantPast
private func hostModels() -> [AnyObject] {
    if Date().timeIntervalSince(modelsCacheAt) < 30, !modelsCache.isEmpty {
        return modelsCache
    }
    guard let cls = hostClass(["LCUITweakHelper",
                               "LiveContainerSwiftUI.LCUITweakHelper"]) as? NSObject.Type else {
        modelsCache = []; modelsCacheAt = Date(); return []
    }
    var models: [AnyObject] = []
    for name in ["apps", "hiddenApps"] {
        let sel = Selector(name)
        guard cls.responds(to: sel) else {
            dgLog("models: LCUITweakHelper.\(name) missing"); continue
        }
        var value: AnyObject?
        safely("models \(name)") { value = dockGoSafePerform(cls, sel) }
        if let array = value as? [AnyObject] {
            models += array.filter { $0 is NSObject }.prefix(500)
            dgLog("models \(name) count=\(array.count)")
        }
    }
    modelsCache = models; modelsCacheAt = Date()
    return models
}

private func iconForBundlePath(_ path: String?) -> UIImage? {
    guard let path, !path.isEmpty else { return nil }
    let fm = FileManager.default
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return nil }
    if let files = try? fm.contentsOfDirectory(atPath: path) {
        let icons = files.filter { $0.lowercased().hasPrefix("appicon") && $0.hasSuffix(".png") }
            .sorted { $0.count > $1.count }
        for f in icons.prefix(8) {
            if let img = UIImage(contentsOfFile: (path as NSString).appendingPathComponent(f)) {
                return img
            }
        }
    }
    return nil
}

private var infoCache: [String: (name: String, icon: UIImage?)] = [:]
private func modelInfo(bundleId: String) -> (name: String, icon: UIImage?)? {
    if let cached = infoCache[bundleId] { return cached }
    for model in hostModels() {
        let bid = kvcString(model, "appInfo.bundleIdentifier") ?? kvcString(model, "bundleIdentifier")
        guard bid == bundleId else { continue }
        let name = kvcString(model, "appInfo.displayName") ?? kvcString(model, "displayName")
        var icon: UIImage?
        safely("modelInfo icon \(bundleId)") {
            icon = iconForBundlePath(kvcString(model, "appInfo.bundlePath") ?? kvcString(model, "bundlePath"))
        }
        let info = (name: name ?? bundleId, icon: icon)
        infoCache[bundleId] = info
        dgLog("modelInfo \(bundleId) name=\(info.name) icon=\(icon != nil)")
        return info
    }
    dgLog("modelInfo no match \(bundleId)")
    return nil
}

/// Weak registry of decorated VCs, fed by hooks/notifications.
final class DockGoRegistry {
    static let shared = DockGoRegistry()
    private var entries: [ObjectIdentifier: WeakVC] = [:]
    var onChange: (() -> Void)?
    private final class WeakVC { weak var vc: UIViewController?; init(_ vc: UIViewController) { self.vc = vc } }

    func register(_ vc: UIViewController, source: String) {
        let key = ObjectIdentifier(vc)
        let isNew = entries[key]?.vc == nil
        entries[key] = WeakVC(vc)
        prune()
        if isNew {
            dgLog("registry + \(bundleId(of: vc) ?? "?") via \(source), total=\(entries.count)")
            onChange?()
        }
    }
    func unregister(_ vc: UIViewController, source: String) {
        // viewDidDisappear fires on minimize too; keep entry, only
        // prune dead VCs. Visibility is read live from the view.
        prune()
        dgLog("registry disappear \(bundleId(of: vc) ?? "?") via \(source), total=\(entries.count)")
        onChange?()
    }
    private func prune() {
        entries = entries.filter { $0.value.vc != nil }
    }
    func bundleId(of vc: UIViewController) -> String? {
        var bid: String?
        safely("registry bundleId") {
            if let sceneVC = kvc(vc, "appSceneVC") as AnyObject? {
                bid = kvcString(sceneVC, "bundleId")
            }
            if bid == nil { bid = kvcString(vc, "bundleId") }
        }
        return bid
    }
    func runningApps() -> [RunningApp] {
        prune()
        var apps: [RunningApp] = []
        for entry in entries.values {
            guard let vc = entry.vc, let bid = bundleId(of: vc) else { continue }
            let info = modelInfo(bundleId: bid)
            apps.append(RunningApp(vc: vc, bundleId: bid,
                                   name: info?.name ?? bid, icon: info?.icon))
        }
        return apps.sorted { $0.name < $1.name }
    }
    var decoratedVCs: [UIViewController] {
        prune()
        return entries.values.compactMap { $0.vc }
    }
    /// One-shot catch-up for windows opened before we loaded.
    /// VC children only, capped; runs on scene activation, never
    /// on a timer.
    func scanOnce(source: String) {
        guard let cls = decoratedClass else { return }
        var found = 0
        safely("scanOnce \(source)") {
            var stack: [UIViewController] = []
            var seen = Set<ObjectIdentifier>()
            for scene in UIApplication.shared.connectedScenes {
                guard let ws = scene as? UIWindowScene else { continue }
                for win in ws.windows where !(win is DockGoWindow) {
                    if let root = win.rootViewController { stack.append(root) }
                }
            }
            var steps = 0
            while let vc = stack.popLast() {
                steps += 1
                if steps > 300 { break }
                guard !seen.contains(ObjectIdentifier(vc)) else { continue }
                seen.insert(ObjectIdentifier(vc))
                if vc.isKind(of: cls) {
                    self.register(vc, source: "scan:\(source)")
                    found += 1
                }
                stack.append(contentsOf: vc.children)
                if let presented = vc.presentedViewController { stack.append(presented) }
            }
            dgLog("scanOnce \(source) steps=\(steps) decorated=\(found)")
        }
    }
}

// MARK: - Hooks (verified, same-class exchange, degrade)

private var installedHooks = Set<String>()
@discardableResult
private func installHook(on cls: AnyClass, selectorName: String,
                         replacementClass: AnyClass, replacementName: String) -> Bool {
    let key = "\(cls).\(selectorName)"
    guard !installedHooks.contains(key) else {
        dgLog("hook \(key) already installed"); return true
    }
    let origSel = Selector(selectorName)
    let newSel = Selector(replacementName)
    guard cls.instancesRespond(to: origSel),
          let original = class_getInstanceMethod(cls, origSel) else {
        dgLog("hook \(key) skipped: selector missing"); return false
    }
    guard let replacement = class_getInstanceMethod(replacementClass, newSel) else {
        dgLog("hook \(key) skipped: replacement missing"); return false
    }
    let origEnc = method_getTypeEncoding(original).map { String(cString: $0) } ?? "?"
    let newEnc = method_getTypeEncoding(replacement).map { String(cString: $0) } ?? "?"
    guard origEnc == newEnc else {
        dgLog("hook \(key) skipped: encoding \(origEnc) != \(newEnc)"); return false
    }
    // 1.1.0 crash root: viewDidAppear:/viewDidDisappear: are NOT
    // overridden by Decorated, so class_getInstanceMethod returned
    // UIViewController's own method and exchanging it poisoned
    // EVERY view controller (dockgo_ selector missing -> crash on
    // LC root appear, LC would not open). Safe swizzle: first try
    // adding the replacement IMP as cls's OWN origSel. If that
    // succeeds the original was inherited: park the inherited IMP
    // under newSel on cls only, never touch the superclass. Only
    // when cls already owns origSel may we exchange, and then both
    // methods are cls-owned.
    let origIMP = method_getImplementation(original)
    let newIMP = method_getImplementation(replacement)
    let enc = method_getTypeEncoding(original)
    if class_addMethod(cls, origSel, newIMP, enc) {
        if !class_addMethod(cls, newSel, origIMP, enc) {
            class_replaceMethod(cls, newSel, origIMP, enc)
        }
        dgLog("hook \(key) inherited-original path (superclass untouched)")
    } else {
        class_addMethod(cls, newSel, newIMP, enc)
        guard let added = class_getInstanceMethod(cls, newSel) else {
            dgLog("hook \(key) skipped: addMethod failed"); return false
        }
        method_exchangeImplementations(original, added)
        dgLog("hook \(key) own-method exchange path")
    }
    guard cls.instancesRespond(to: origSel), cls.instancesRespond(to: newSel) else {
        dgLog("hook \(key) skipped: post-check failed"); return false
    }
    installedHooks.insert(key)
    dgLog("hook \(key) installed enc=\(origEnc)")
    return true
}

final class DockGoHooks: NSObject {
    @objc func dockgo_viewDidAppear(_ animated: Bool) {
        safely("hook viewDidAppear orig") {
            if self.responds(to: Selector("dockgo_viewDidAppear:")) {
                self.dockgo_viewDidAppear(animated)
            } else { dgLog("hook viewDidAppear: original missing, skipped") }
        }
        safely("hook viewDidAppear registry") {
            let vc = unsafeBitCast(self, to: UIViewController.self)
            DockGoRegistry.shared.register(vc, source: "viewDidAppear")
            if DockGoSettings.shared.hideOfficial {
                enforceOfficialHidden(on: vc)
            }
        }
    }
    @objc func dockgo_viewDidDisappear(_ animated: Bool) {
        safely("hook viewDidDisappear orig") {
            if self.responds(to: Selector("dockgo_viewDidDisappear:")) {
                self.dockgo_viewDidDisappear(animated)
            } else { dgLog("hook viewDidDisappear: original missing, skipped") }
        }
        safely("hook viewDidDisappear registry") {
            let vc = unsafeBitCast(self, to: UIViewController.self)
            DockGoRegistry.shared.unregister(vc, source: "viewDidDisappear")
        }
    }
    @objc func dockgo_updateVerticalConstraints() {
        safely("hook updateVerticalConstraints orig") {
            if self.responds(to: Selector("dockgo_updateVerticalConstraints")) {
                self.dockgo_updateVerticalConstraints()
            } else { dgLog("hook updateVerticalConstraints: original missing, skipped") }
        }
        safely("hook updateVerticalConstraints hide") {
            guard DockGoSettings.shared.hideOfficial else { return }
            let vc = unsafeBitCast(self, to: UIViewController.self)
            hideNavBar(of: vc)
        }
    }
}

private func installAllHooks() {
    guard let cls = decoratedClass else {
        dgLog("hooks skipped: Decorated class missing (degraded, scan only)")
        return
    }
    for name in ["viewDidAppear:", "viewDidDisappear:", "updateVerticalConstraints",
                 "navigationBar", "isMaximized", "setIsMaximized:", "appSceneVC",
                 "minimizeWindow", "maximizeWindow", "closeWindow"] {
        dgLog("verify Decorated.\(name) = \(cls.instancesRespond(to: Selector(name)))")
    }
    let st = DockGoSettings.shared
    dgLog("hook switches appear=\(st.hookViewDidAppear) disappear=\(st.hookViewDidDisappear) uvc=\(st.hookUpdateVerticalConstraints)")
    if st.hookViewDidAppear {
        installHook(on: cls, selectorName: "viewDidAppear:",
                    replacementClass: DockGoHooks.self, replacementName: "dockgo_viewDidAppear:")
    } else { dgLog("hook viewDidAppear: disabled by switch") }
    if st.hookViewDidDisappear {
        installHook(on: cls, selectorName: "viewDidDisappear:",
                    replacementClass: DockGoHooks.self, replacementName: "dockgo_viewDidDisappear:")
    } else { dgLog("hook viewDidDisappear: disabled by switch") }
    if st.hideOfficial && st.hookUpdateVerticalConstraints {
        installHook(on: cls, selectorName: "updateVerticalConstraints",
                    replacementClass: DockGoHooks.self,
                    replacementName: "dockgo_updateVerticalConstraints")
    }
    if let dm = dockManagerClass {
        dgLog("verify DockManager.shared = \(dm.responds(to: Selector("shared")))")
        for name in ["isCollapsed", "setIsCollapsed:", "toggleDockCollapse",
                     "minimizeAllWindowsWithExcept:", "hostingController"] {
            dgLog("verify DockManager.\(name) = \(dm.instancesRespond(to: Selector(name)))")
        }
    }
}

// MARK: - Official top bar / dock hiding

private var navBarOriginalHeight: [ObjectIdentifier: CGFloat] = [:]
private func hideNavBar(of vc: UIViewController) {
    guard vc.responds(to: Selector("navigationBar")),
          let navBar = kvc(vc, "navigationBar") as? UIView else { return }
    let key = ObjectIdentifier(navBar)
    if navBarOriginalHeight[key] == nil {
        for c in navBar.constraints where c.firstAttribute == .height && c.constant > 0 {
            navBarOriginalHeight[key] = c.constant
        }
    }
    navBar.isHidden = true
    navBar.alpha = 0
    for c in navBar.constraints where c.firstAttribute == .height { c.constant = 0 }
}
private func restoreNavBars() {
    for vc in DockGoRegistry.shared.decoratedVCs {
        guard let navBar = kvc(vc, "navigationBar") as? UIView else { continue }
        navBar.isHidden = false
        navBar.alpha = 1
        if let h = navBarOriginalHeight[ObjectIdentifier(navBar)] {
            for c in navBar.constraints where c.firstAttribute == .height { c.constant = h }
        }
        call(vc, "updateVerticalConstraints")
    }
    navBarOriginalHeight.removeAll()
}

private var originalConfig: [String: Bool] = [:]
private func appGroupDefaults() -> UserDefaults? {
    for clsName in ["LCSharedUtils", "LCUtils"] {
        guard let cls = NSClassFromString(clsName) as? NSObject.Type,
              cls.responds(to: Selector("appGroupID")) else { continue }
        var gid: String?
        safely("appGroupID") { gid = dockGoSafePerform(cls, Selector("appGroupID")) as? String }
        if let gid, !gid.isEmpty, let suite = UserDefaults(suiteName: gid) {
            dgLog("appGroup suite via \(clsName)")
            return suite
        }
    }
    dgLog("appGroup suite not found")
    return nil
}
private func applyOfficialConfig() {
    let hide = DockGoSettings.shared.hideOfficial
    let suite = appGroupDefaults()
    let targets: [(UserDefaults?, String)] = [
        (suite, "LCHideCollapsedDock"),
        (suite, "LCLaunchMultitaskMaximized"),
        (UserDefaults.standard, "LCLaunchMultitaskMaximized"),
    ]
    for (defaults, key) in targets {
        guard let defaults else { continue }
        let storeKey = "\(ObjectIdentifier(defaults)).\(key)"
        if hide {
            if originalConfig[storeKey] == nil {
                originalConfig[storeKey] = defaults.object(forKey: key) as? Bool ?? false
            }
            if !defaults.bool(forKey: key) {
                defaults.set(true, forKey: key)
                dgLog("config \(key)=true")
            }
        } else if let original = originalConfig[storeKey] {
            defaults.set(original, forKey: key)
            originalConfig[storeKey] = nil
            dgLog("config \(key) restored \(original)")
        }
    }
}
private func collapseOfficialDock() {
    guard let manager = dockManager() else {
        dgLog("official dock: manager unavailable, config only"); return
    }
    safely("collapse official dock") {
        if kvcBool(manager, "isCollapsed") == false {
            if manager.responds(to: Selector("toggleDockCollapse")) {
                call(manager, "toggleDockCollapse")
                dgLog("official dock toggleDockCollapse")
            } else if manager.responds(to: Selector("setIsCollapsed:")) {
                dockGoSafeSetValue(manager, NSNumber(value: true), "isCollapsed" as NSString)
                dgLog("official dock setIsCollapsed=true")
            }
            call(manager, "notifyDockCollapseChanged")
        }
        if let hosting = kvc(manager, "hostingController") as AnyObject?,
           let view = kvc(hosting, "view") as? UIView, !view.isHidden {
            view.isHidden = true
            view.alpha = 0
            dgLog("official dock hosting view hidden")
        }
    }
}
private func enforceOfficialHidden(on vc: UIViewController) {
    safely("enforce config") { applyOfficialConfig() }
    safely("enforce dock") { collapseOfficialDock() }
    safely("enforce top bar") {
        if kvcBool(vc, "isMaximized") == false,
           vc.responds(to: Selector("setIsMaximized:")) {
            dockGoSafeSetValue(vc, NSNumber(value: true), "isMaximized" as NSString)
            dgLog("enforce setIsMaximized=true")
        }
        call(vc, "updateVerticalConstraints")
        hideNavBar(of: vc)
    }
}
private func enforceOfficialHiddenAll() {
    safely("enforce config") { applyOfficialConfig() }
    safely("enforce dock") { collapseOfficialDock() }
    for vc in DockGoRegistry.shared.decoratedVCs {
        enforceOfficialHidden(on: vc)
    }
}

// MARK: - Launch / switch via host APIs

/// Make the host window key again before a host launch. The host
/// derives rootVC from keyWindow (see DockGoWindow.canBecomeKey);
/// picker dismissal can leave the overlay key on older builds, so
/// explicitly re-key the host window whose root is not ours.
private func restoreHostKeyWindow() {
    for scene in UIApplication.shared.connectedScenes {
        guard let ws = scene as? UIWindowScene else { continue }
        let keyRoot = ws.keyWindow?.rootViewController
        dgLog("launch keyWindow root=\(keyRoot.map { String(describing: type(of: $0)) } ?? "nil")")
        if let key = ws.keyWindow, !(key is DockGoWindow) { return }
        // Prefer a normal-level host window (SwiftUI hosting root).
        let host = ws.windows.first {
            !($0 is DockGoWindow) && $0.windowLevel == .normal && !$0.isHidden
        } ?? ws.windows.first { !($0 is DockGoWindow) && !$0.isHidden }
        if let host {
            host.makeKey()
            dgLog("launch host window re-keyed root=\(host.rootViewController.map { String(describing: type(of: $0)) } ?? "nil")")
            return
        }
    }
    dgLog("launch: no host window to re-key")
}

private func launchModel(_ model: AnyObject) {
    // Picker actionSheet is still dismissing when this is called;
    // wait for dismissal, then re-key host window, then launch so
    // host rootVC = SwiftUI hosting controller, not overlay root.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
        safely("launch restore key") { restoreHostKeyWindow() }
        launchModelNow(model)
    }
}

private func launchModelNow(_ model: AnyObject) {
    let name = kvcString(model, "appInfo.displayName") ?? kvcString(model, "displayName") ?? "App"
    let bid = kvcString(model, "appInfo.bundleIdentifier") ?? kvcString(model, "bundleIdentifier")
    // dataUUID candidates, logged so a miss is diagnosable.
    var dataUUID = kvcString(model, "dataUUID")
        ?? kvcString(model, "appInfo.dataUUID")
        ?? kvcString(model, "containerFolderName")
    if dataUUID == nil, let containers = kvc(model, "containers") as? [AnyObject],
       let first = containers.first {
        dataUUID = (first as? [String: Any])?["folderName"] as? String
            ?? kvcString(first, "folderName")
    }
    dgLog("launch \(name) bid=\(bid ?? "nil") dataUUID=\(dataUUID ?? "nil")")
    // Host launchMultitaskGuestApp reads selected/selectedContainer
    // from standard defaults (LCUtils.m), then clears them.
    if let bid { UserDefaults.standard.set(bid, forKey: "selected") }
    if let dataUUID { UserDefaults.standard.set(dataUUID, forKey: "selectedContainer") }
    let sel = Selector("launchMultitaskGuestApp:completionHandler:")
    for clsName in ["LCUtils", "LCSharedUtils"] {
        guard let cls = NSClassFromString(clsName) as? NSObject.Type else {
            dgLog("launch: \(clsName) class missing"); continue
        }
        guard cls.responds(to: sel) else {
            dgLog("launch: \(clsName).launchMultitaskGuestApp missing"); continue
        }
        typealias LaunchFn = @convention(c) (AnyObject, Selector, NSString,
                                             @escaping (NSNumber?, NSError?) -> Void) -> Void
        let fn = unsafeBitCast(cls.method(for: sel), to: LaunchFn.self)
        safely("launch via \(clsName)") {
            fn(cls, sel, name as NSString) { pid, error in
                dgLog("launch completion pid=\(String(describing: pid)) error=\(String(describing: error))")
                DispatchQueue.main.async {
                    DockGoRegistry.shared.scanOnce(source: "launchCompletion")
                }
            }
        }
        dgLog("launch dispatched via \(clsName)")
        return
    }
    // Fallback: model runFromObjectiveC (older host).
    let runSel = Selector("runFromObjectiveCWithMultitask:containerFolderName:bundleIdOverride:urlStr:forceJIT:completionHandler:")
    guard model.responds(to: runSel) else {
        dgLog("launch failed: no host launch API found"); return
    }
    typealias RunFn = @convention(c) (AnyObject, Selector, NSNumber?, NSString?,
                                      NSString?, NSString?, NSNumber?,
                                      @escaping (NSError?) -> Void) -> Void
    let fn = unsafeBitCast(model.method(for: runSel), to: RunFn.self)
    safely("launch fallback runFromObjectiveC") {
        fn(model, runSel, NSNumber(value: true), dataUUID as NSString?, nil, nil, nil) { error in
            dgLog("launch fallback completion error=\(String(describing: error))")
        }
    }
}

// MARK: - Overlay window (passthrough)

final class DockGoPassthroughView: UIView {
    var hitAreas: [UIView] = []
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        for area in hitAreas where !area.isHidden && area.alpha > 0.05 {
            let p = convert(point, to: area)
            if area.bounds.contains(p), let hit = area.hitTest(p, with: event) {
                return hit
            }
        }
        return nil  // passthrough to guest/host below
    }
}

final class DockGoWindow: UIWindow {
    // 1.1.2: NEVER become key. Host launchMultitaskGuestApp picks
    // rootVC = connectedScenes.anyObject.keyWindow.rootViewController
    // (LCUtils.m). If the overlay (plain UIViewController root) is
    // key when ＋ launches, DecoratedAppSceneViewController gets the
    // overlay root as parent while its view belongs under the SwiftUI
    // hosting controller -> UIKit parent-VC mismatch exception.
    override var canBecomeKey: Bool { false }
    override var canBecomeFirstResponder: Bool { false }
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // Presented alerts/settings must receive touches.
        if rootViewController?.presentedViewController != nil {
            return super.hitTest(point, with: event)
        }
        guard let root = rootViewController?.view else { return nil }
        return root.hitTest(point, with: event)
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
    private var expanded = false
    private var allHidden = false
    private var started = false
    private var booted = false
    private var setupRetries = 0
    private let settings = DockGoSettings.shared

    func start() {
        guard !started else { dgLog("start ignored: already started"); return }
        started = true
        // One-time gate: escape any persisted 1.1.0 hideOfficial=true.
        if !UserDefaults.standard.bool(forKey: "dockgo.gate111") {
            UserDefaults.standard.set(true, forKey: "dockgo.gate111")
            settings.hideOfficial = false
            dgLog("gate111: hideOfficial force-reset to false")
        }
        dgLog("DockGo \(dgVersion) start hideOfficial=\(settings.hideOfficial)")
        safely("install hooks") { installAllHooks() }
        if settings.hideOfficial {
            safely("apply config") { applyOfficialConfig() }
        }
        DockGoRegistry.shared.onChange = { [weak self] in
            DispatchQueue.main.async { self?.refreshBadge() }
        }
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(sceneActivated),
                       name: UIScene.didActivateNotification, object: nil)
        nc.addObserver(self, selector: #selector(windowBecameVisible),
                       name: UIWindow.didBecomeVisibleNotification, object: nil)
        // Overlay delayed well past LC first frame; scan only after
        // overlay exists. Startup path stays inert until booted.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            safely("setupWindow") { self.setupWindow() }
            self.booted = true
            dgLog("booted (overlay path armed)")
            DockGoRegistry.shared.scanOnce(source: "start")
            self.refreshBadge()
        }
        dgLog("controller started")
    }

    @objc private func sceneActivated() {
        guard booted else { dgLog("sceneActivate ignored: not booted"); return }
        DockGoRegistry.shared.scanOnce(source: "sceneActivate")
        refreshBadge()
        if settings.hideOfficial { enforceOfficialHiddenAll() }
    }
    @objc private func windowBecameVisible(_ note: Notification) {
        guard booted else { return }
        guard let win = note.object as? UIWindow, !(win is DockGoWindow) else { return }
        DockGoRegistry.shared.scanOnce(source: "windowVisible")
        refreshBadge()
    }

    private func setupWindow() {
        guard window == nil else { return }
        guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first else {
            setupRetries += 1
            guard setupRetries <= 10 else {
                dgLog("setupWindow gave up after 10 retries (no scene)"); return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.setupWindow() }
            return
        }
        let win = DockGoWindow(windowScene: scene)
        win.windowLevel = .alert + 1
        win.backgroundColor = .clear
        let root = UIViewController()
        let passthrough = DockGoPassthroughView()
        passthrough.backgroundColor = .clear
        root.view = passthrough
        win.rootViewController = root
        win.isHidden = false
        window = win
        buildHandle(in: passthrough)
        buildBar(in: passthrough)
        passthrough.hitAreas = [handle, bar]
        layoutHandle()
        dgLog("overlay window ready (passthrough)")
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
        handle.setTitleColor(.white, for: .normal)
        handle.titleLabel?.font = .systemFont(ofSize: 20, weight: .semibold)
        countLabel = UILabel()
        countLabel.font = .systemFont(ofSize: 11, weight: .bold)
        countLabel.textColor = .white
        countLabel.textAlignment = .center
        countLabel.backgroundColor = .systemBlue
        countLabel.layer.cornerRadius = 9
        countLabel.clipsToBounds = true
        countLabel.isHidden = true
        handle.addSubview(countLabel)
        handle.addTarget(self, action: #selector(handleTapped), for: .touchUpInside)
        // Long-press 0.5s drag (Switcher); settings via gear in bar.
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleDragged(_:)))
        lp.minimumPressDuration = 0.5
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
        guard let parent = window?.rootViewController?.view, handle != nil else { return }
        let w: CGFloat = 20, h: CGFloat = 56
        let x = settings.onRight ? parent.bounds.width - w : 0
        let cy = parent.bounds.height * CGFloat(settings.handleYRatio)
        let y = max(60, min(cy - h / 2, parent.bounds.height - h - 60))
        handle.frame = CGRect(x: x, y: y, width: w, height: h)
        handle.setTitle(settings.onRight ? "‹" : "›", for: .normal)
        countLabel.frame = CGRect(x: 1, y: 2, width: 18, height: 18)
        handle.isHidden = allHidden || expanded
    }

    private func refreshBadge() {
        guard countLabel != nil else { return }
        let count = DockGoRegistry.shared.runningApps().count
        countLabel.text = "\(count)"
        countLabel.isHidden = !settings.showCount || count == 0
        if !expanded { layoutHandle() }
        dgLog("badge running=\(count)")
    }

    func toggleAllHidden() {
        allHidden.toggle()
        if allHidden { collapse() }
        layoutHandle()
        dgLog("shake toggle allHidden=\(allHidden)")
    }

    // MARK: Gestures

    @objc private func handleTapped() { expand() }

    @objc private func handleDragged(_ gesture: UILongPressGestureRecognizer) {
        guard let parent = window?.rootViewController?.view else { return }
        let point = gesture.location(in: parent)
        switch gesture.state {
        case .began:
            dgLog("handle drag began")
            handle.alpha = 0.7
        case .changed:
            settings.handleYRatio = Double(point.y / parent.bounds.height)
            layoutHandle()
        case .ended, .cancelled:
            handle.alpha = 1
            settings.onRight = point.x > parent.bounds.width / 2  // snap edge
            settings.handleYRatio = Double(point.y / parent.bounds.height)
            layoutHandle()
            dgLog("handle snapped right=\(settings.onRight) ratio=\(settings.handleYRatio)")
        default:
            break
        }
    }

    // MARK: Expand / collapse

    private func expand() {
        DockGoRegistry.shared.scanOnce(source: "expand")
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
        currentApps = DockGoRegistry.shared.runningApps()
        let inApp = currentApps.contains { $0.isVisible }
        dgLog("rebuildBar running=\(currentApps.count) inApp=\(inApp)")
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
        barStack.addArrangedSubview(
            iconButton(image: nil, system: "gearshape.fill", action: #selector(settingsTapped)))
    }

    // MARK: Actions

    @objc private func appTapped(_ sender: UIButton) {
        guard currentApps.indices.contains(sender.tag) else { return }
        let target = currentApps[sender.tag]
        guard let targetVC = target.vc else {
            dgLog("switch skipped: vc gone \(target.bundleId)"); collapse(); return
        }
        safely("switch") {
            if let manager = dockManager(),
               manager.responds(to: Selector("minimizeAllWindowsWithExcept:")) {
                typealias Fn = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
                let fn = unsafeBitCast(
                    manager.method(for: Selector("minimizeAllWindowsWithExcept:")), to: Fn.self)
                fn(manager, Selector("minimizeAllWindowsWithExcept:"), targetVC)
                dgLog("switch minimizeAllWindowsWithExcept")
            } else {
                for app in self.currentApps where app.vc !== targetVC && app.isVisible {
                    if let vc = app.vc { call(vc, "minimizeWindow") }
                }
            }
            if !call(targetVC, "maximizeWindow") {
                targetVC.view.isHidden = false
                targetVC.view.alpha = 1
                targetVC.view.superview?.bringSubviewToFront(targetVC.view)
            }
        }
        dgLog("switch to \(target.bundleId)")
        collapse()
    }

    @objc private func homeTapped() {
        safely("home") {
            if let manager = dockManager(),
               manager.responds(to: Selector("minimizeAllWindowsWithExcept:")) {
                typealias Fn = @convention(c) (AnyObject, Selector, AnyObject?) -> Void
                let fn = unsafeBitCast(
                    manager.method(for: Selector("minimizeAllWindowsWithExcept:")), to: Fn.self)
                fn(manager, Selector("minimizeAllWindowsWithExcept:"), nil)
            } else {
                for app in DockGoRegistry.shared.runningApps() where app.isVisible {
                    if let vc = app.vc { call(vc, "minimizeWindow") }
                }
            }
        }
        dgLog("home: minimize all")
        collapse()
    }

    @objc private func homeLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        safely("close all") {
            for app in DockGoRegistry.shared.runningApps() {
                if let vc = app.vc { call(vc, "closeWindow") }
            }
        }
        dgLog("home long press: close all")
        collapse()
    }

    @objc private func plusTapped() {
        collapseTimer?.invalidate()
        showPicker()
    }
    @objc private func settingsTapped() {
        collapseTimer?.invalidate()
        showSettings()
    }

    // MARK: Picker / settings

    private func showPicker() {
        let models = hostModels()
        let alert = UIAlertController(title: "打开应用", message: nil, preferredStyle: .actionSheet)
        for model in models {
            let name = kvcString(model, "appInfo.displayName") ?? kvcString(model, "displayName") ?? "App"
            alert.addAction(UIAlertAction(title: name, style: .default) { [weak self] _ in
                launchModel(model)
                self?.collapse()
            })
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
            self?.scheduleCollapse()
        })
        present(alert)
    }

    private func showSettings() {
        let s = settings
        let alert = UIAlertController(title: "DockGo 设置", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(
            title: "把手位置：\(s.onRight ? "右" : "左")（点按切换）", style: .default) { [weak self] _ in
            s.onRight.toggle(); self?.layoutHandle(); self?.scheduleCollapse()
        })
        for sec in [3.0, 5.0, 8.0, 15.0] {
            alert.addAction(UIAlertAction(
                title: "自动收回：\(Int(sec)) 秒\(s.collapseSeconds == sec ? " ✓" : "")",
                style: .default) { [weak self] _ in s.collapseSeconds = sec; self?.scheduleCollapse() })
        }
        for op in [0.6, 0.85, 1.0] {
            alert.addAction(UIAlertAction(
                title: "透明度：\(Int(op * 100))%\(abs(s.opacity - op) < 0.01 ? " ✓" : "")",
                style: .default) { [weak self] _ in
                s.opacity = op; self?.bar.alpha = CGFloat(op); self?.scheduleCollapse()
            })
        }
        alert.addAction(UIAlertAction(
            title: "展开方向：\(s.expandUp ? "向上" : "居中")（点按切换）", style: .default) { [weak self] _ in
            s.expandUp.toggle(); self?.scheduleCollapse()
        })
        alert.addAction(UIAlertAction(
            title: "显示运行数量：\(s.showCount ? "开" : "关")", style: .default) { [weak self] _ in
            s.showCount.toggle(); self?.refreshBadge(); self?.scheduleCollapse()
        })
        alert.addAction(UIAlertAction(
            title: "隐藏官方顶栏/Dock：\(s.hideOfficial ? "开" : "关")", style: .default) { [weak self] _ in
            s.hideOfficial.toggle()
            if s.hideOfficial {
                safely("toggle hooks") { installAllHooks() }
                safely("toggle enforce") { enforceOfficialHiddenAll() }
            } else {
                safely("toggle restore config") { applyOfficialConfig() }
                safely("toggle restore navBars") { restoreNavBars() }
            }
            dgLog("hideOfficial toggled \(s.hideOfficial)")
            self?.scheduleCollapse()
        })
        alert.addAction(UIAlertAction(
            title: "摇一摇全隐：\(s.shakeHide ? "开" : "关")", style: .default) { [weak self] _ in
            s.shakeHide.toggle(); self?.scheduleCollapse()
        })
        alert.addAction(UIAlertAction(title: "完成", style: .cancel) { [weak self] _ in
            self?.scheduleCollapse()
        })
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
