import UIKit
import Foundation
import ObjectiveC

// DockGo 1.0.4 — LC multitask reskin plugin (UIAddOn, host process).
// G+F: edge handle -> expanded glass bar of running apps.
// 1.0.4: 1.0.3 still crashed in running-app enumeration with
// hideOfficial=false (poll enforce done, crash before running=,
// after a few successful polls). Root cause: @_silgen_name helpers
// returning AnyObject are treated by Swift as +1 owned, but the
// ObjC side returns +0, so every poll over-released host objects
// (KVC values, apps() array) until a wild pointer crashed LC;
// @try cannot catch EXC_BAD_ACCESS. Helpers now return Unmanaged
// and takeUnretainedValue. Enumeration logs every step, each step
// @try-wrapped, model/icon info cached, RunningApp holds vc weakly.
// Hide-official defaults ON again: LCHideCollapsedDock config +
// maximized + selector-verified swizzle/direct navBar hide.
// Double-tap intentionally unassigned (future background cards).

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
        try? Data().write(to: url)  // cap log growth from step logging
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
    // 1.0.4: default ON (config + maximized + selector-verified
    // hook). Gate bump forces it on once for installs that 1.0.3
    // forced off; after that the settings toggle persists.
    var hideOfficial: Bool {
        get {
            if d.integer(forKey: "dockgo.hideOfficialGate") < 4 {
                d.set(4, forKey: "dockgo.hideOfficialGate")
                d.set(true, forKey: "dockgo.hideOfficial")
                return true
            }
            return d.object(forKey: "dockgo.hideOfficial") as? Bool ?? true
        }
        set { d.set(newValue, forKey: "dockgo.hideOfficial") }
    }
    var shakeHide: Bool { get { d.object(forKey: "dockgo.shakeHide") as? Bool ?? true }
                          set { d.set(newValue, forKey: "dockgo.shakeHide") } }
    var handleY: Double { get { let v = d.double(forKey: "dockgo.handleY"); return v > 0 ? v : 0.5 }
                          set { d.set(newValue, forKey: "dockgo.handleY") } }
}

// MARK: - Host reflection helpers (never linked, all gated)

// Ownership: the ObjC helpers return +0 (ARC autoreleased). Declaring
// them as returning AnyObject makes Swift treat the result as +1 and
// over-release host objects every poll -> wild-pointer crash after a
// few polls (1.0.3). Unmanaged + takeUnretainedValue pairs correctly:
// Swift retains only when it stores the value.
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

/// Run a host-touching step under ObjC @try; log exception, never crash.
@discardableResult
private func safely(_ label: String, _ body: @escaping () -> Void) -> Bool {
    if let err = _dockGoRunSafely(body)?.takeUnretainedValue() {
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
    guard obj is NSObject, obj.responds(to: Selector(key)) else { return nil }
    return dockGoSafeValueForKey(obj, key as NSString)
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
/// Call only a selector verified to exist on this object.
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

struct RunningApp {
    // Weak: never retain a guest scene VC past its window closing.
    weak var vc: UIViewController?    // DecoratedAppSceneViewController
    let bundleId: String
    let name: String
    let icon: UIImage?
    var isVisible: Bool {
        guard let vc, vc.isViewLoaded, let view = vc.view else { return false }
        return view.window != nil && !view.isHidden && view.alpha > 0.1
    }
}

private func hostWindows() -> [UIWindow] {
    var windows: [UIWindow] = []
    safely("hostWindows") {
        windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .filter { !($0 is DockGoWindow) }
    }
    return windows
}

private func decoratedVCs(logPrefix: String = "enum") -> [UIViewController] {
    // VC hierarchy only, iterative with seen-set. Never walk guest
    // view trees (remote views -> crash when an app opens). Every
    // extraction step is @try-wrapped and logged (1.0.4).
    var found: [UIViewController] = []
    var seen = Set<ObjectIdentifier>()
    var stack: [(UIViewController, Int)] = []
    let windows = hostWindows()
    dgLog("\(logPrefix) windows=\(windows.count)")
    for (i, win) in windows.enumerated() {
        var root: UIViewController?
        safely("\(logPrefix) window[\(i)] root") { root = win.rootViewController }
        dgLog("\(logPrefix) window[\(i)] root=\(root.map { String(describing: type(of: $0)) } ?? "nil")")
        if let root { stack.append((root, 0)) }
    }
    var steps = 0
    while let (vc, depth) = stack.popLast() {
        steps += 1
        if steps > 500 { dgLog("\(logPrefix) walk cap 500, stop"); break }
        guard depth < 50, !seen.contains(ObjectIdentifier(vc)) else { continue }
        seen.insert(ObjectIdentifier(vc))
        let clsName = String(describing: type(of: vc))
        if clsName == "DecoratedAppSceneViewController" {
            found.append(vc)
            dgLog("\(logPrefix) found decorated #\(found.count) depth=\(depth)")
        }
        var children: [UIViewController] = []
        var presented: UIViewController?
        safely("\(logPrefix) children of \(clsName)") { children = vc.children }
        safely("\(logPrefix) presented of \(clsName)") { presented = vc.presentedViewController }
        for child in children { stack.append((child, depth + 1)) }
        if let presented { stack.append((presented, depth + 1)) }
    }
    dgLog("\(logPrefix) walk steps=\(steps) decorated=\(found.count)")
    return found
}

private var modelsCache: [AnyObject] = []
private var modelsCacheAt = Date.distantPast
private func hostModels(logPrefix: String = "enum") -> [AnyObject] {
    let age = Date().timeIntervalSince(modelsCacheAt)
    if age < 30, !modelsCache.isEmpty {
        dgLog("\(logPrefix) models cache hit count=\(modelsCache.count)")
        return modelsCache
    }
    if age < 5, modelsCache.isEmpty, modelsCacheAt != .distantPast {
        dgLog("\(logPrefix) models cache empty, retry later")
        return modelsCache
    }
    guard let cls = NSClassFromString("LCUITweakHelper") as? NSObject.Type else {
        dgLog("\(logPrefix) LCUITweakHelper class missing")
        modelsCache = []; modelsCacheAt = Date()
        return []
    }
    var models: [AnyObject] = []
    for name in ["apps", "hiddenApps"] {
        let sel = Selector(name)
        guard cls.responds(to: sel) else {
            dgLog("\(logPrefix) LCUITweakHelper.\(name) selector missing, skip")
            continue
        }
        var value: AnyObject?
        safely("\(logPrefix) LCUITweakHelper.\(name)") {
            value = dockGoSafePerform(cls, sel)
        }
        dgLog("\(logPrefix) \(name) -> \(value.map { String(describing: type(of: $0)) } ?? "nil")")
        if let array = value as? [AnyObject] {
            let valid = array.filter { $0 is NSObject }
            dgLog("\(logPrefix) \(name) count=\(array.count) valid=\(valid.count)")
            models += valid.prefix(500)
        } else if value != nil {
            dgLog("\(logPrefix) \(name) not an array, skip")
        }
    }
    modelsCache = models; modelsCacheAt = Date()
    dgLog("\(logPrefix) models total=\(models.count)")
    return models
}

private func iconForBundlePath(_ path: String?) -> UIImage? {
    guard let path, !path.isEmpty else { return nil }
    let fm = FileManager.default
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return nil }
    // Prefer largest AppIcon png in bundle root.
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
private func modelInfo(bundleId: String, logPrefix: String) -> (name: String, icon: UIImage?)? {
    if let cached = infoCache[bundleId] {
        dgLog("\(logPrefix) modelInfo cache hit \(bundleId)")
        return cached
    }
    for (i, model) in hostModels(logPrefix: logPrefix).enumerated() {
        var bid: String?
        safely("\(logPrefix) model[\(i)] bundleId") {
            bid = kvcString(model, "appInfo.bundleIdentifier") ?? kvcString(model, "bundleIdentifier")
        }
        guard bid == bundleId else { continue }
        var name: String?
        var path: String?
        safely("\(logPrefix) model[\(i)] name/path") {
            name = kvcString(model, "appInfo.displayName")
            path = kvcString(model, "appInfo.bundlePath")
        }
        var icon: UIImage?
        safely("\(logPrefix) model[\(i)] icon") { icon = iconForBundlePath(path) }
        let info = (name: name ?? bundleId, icon: icon)
        infoCache[bundleId] = info
        dgLog("\(logPrefix) modelInfo \(bundleId) name=\(info.name) icon=\(icon != nil)")
        return info
    }
    dgLog("\(logPrefix) modelInfo no match \(bundleId)")
    return nil
}

private func runningApps(logPrefix: String = "enum") -> [RunningApp] {
    dgLog("\(logPrefix) runningApps begin")
    let vcs = decoratedVCs(logPrefix: logPrefix)
    var apps: [RunningApp] = []
    for (i, vc) in vcs.enumerated() {
        var sceneVC: AnyObject?
        safely("\(logPrefix) vc[\(i)] appSceneVC") {
            sceneVC = kvc(vc, "appSceneVC") as AnyObject?
        }
        dgLog("\(logPrefix) vc[\(i)] appSceneVC=\(sceneVC.map { String(describing: type(of: $0)) } ?? "nil")")
        guard let sceneVC, sceneVC is NSObject else { continue }
        var bid: String?
        safely("\(logPrefix) vc[\(i)] bundleId") {
            bid = kvcString(sceneVC, "bundleId")
        }
        dgLog("\(logPrefix) vc[\(i)] bundleId=\(bid ?? "nil")")
        guard let bid else { continue }
        let info = modelInfo(bundleId: bid, logPrefix: logPrefix)
        apps.append(RunningApp(vc: vc, bundleId: bid,
                               name: info?.name ?? bid, icon: info?.icon))
        dgLog("\(logPrefix) vc[\(i)] appended total=\(apps.count)")
    }
    dgLog("\(logPrefix) runningApps end count=\(apps.count)")
    return apps
}

// MARK: - Official bar/dock hiding (config + maximized + verified hook)

private var hostSelectorsVerified = false
/// Log which host selectors really exist before anything hooks or
/// calls them (1.0.4). Instance selectors checked on the class, so
/// no singleton is instantiated just to probe.
private func verifyHostSelectorsOnce() {
    guard !hostSelectorsVerified else { return }
    hostSelectorsVerified = true
    if let cls = NSClassFromString("DecoratedAppSceneViewController") {
        for name in ["updateVerticalConstraints", "navigationBar", "isMaximized",
                     "setIsMaximized:", "appSceneVC", "minimizeWindow", "closeWindow"] {
            dgLog("verify Decorated.\(name) = \(cls.instancesRespond(to: Selector(name)))")
        }
    } else {
        dgLog("verify DecoratedAppSceneViewController class missing")
    }
    if let cls = NSClassFromString("MultitaskDockManager") as? NSObject.Type {
        dgLog("verify DockManager.shared = \(cls.responds(to: Selector("shared")))")
        for name in ["isCollapsed", "setIsCollapsed:", "hostingController",
                     "notifyDockCollapseChanged"] {
            dgLog("verify DockManager.\(name) = \(cls.instancesRespond(to: Selector(name)))")
        }
    } else {
        dgLog("verify MultitaskDockManager class missing")
    }
    if let cls = NSClassFromString("LCUITweakHelper") as? NSObject.Type {
        for name in ["apps", "hiddenApps"] {
            dgLog("verify LCUITweakHelper.\(name) = \(cls.responds(to: Selector(name)))")
        }
    } else {
        dgLog("verify LCUITweakHelper class missing")
    }
}

private var swizzled = false
private func installSwizzle() {
    verifyHostSelectorsOnce()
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
    guard cls.instancesRespond(to: origSel),
          let original = class_getInstanceMethod(cls, origSel) else {
        dgLog("swizzle skipped: updateVerticalConstraints missing"); return
    }
    guard let replacement = class_getInstanceMethod(DockGoSwizzle.self, newSel) else {
        dgLog("swizzle skipped: replacement method missing"); return
    }
    let origEnc = method_getTypeEncoding(original).map { String(cString: $0) } ?? "?"
    let newEnc = method_getTypeEncoding(replacement).map { String(cString: $0) } ?? "?"
    dgLog("swizzle encodings orig=\(origEnc) new=\(newEnc)")
    guard origEnc == newEnc else {
        dgLog("swizzle skipped: type encoding mismatch"); return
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
    guard class_getInstanceMethod(cls, origSel) != nil,
          class_getInstanceMethod(cls, newSel) != nil else {
        dgLog("swizzle post-check failed"); return
    }
    swizzled = true
    dgLog("swizzle installed on updateVerticalConstraints (same-class exchange)")
}

private var navBarOriginalHeight: [ObjectIdentifier: CGFloat] = [:]
/// Directly hide a decorated VC's navigationBar (top-left title +
/// top-right three buttons). Poll re-applies; swizzle re-applies on
/// every host layout. Original height stored for restore.
private func hideNavBar(of vc: UIViewController) {
    guard vc.responds(to: Selector("navigationBar")),
          let navBar = kvc(vc, "navigationBar") as? UIView else {
        dgLog("hideNavBar: navigationBar missing on \(type(of: vc))")
        return
    }
    let key = ObjectIdentifier(navBar)
    if navBarOriginalHeight[key] == nil {
        for c in navBar.constraints where c.firstAttribute == .height && c.constant > 0 {
            navBarOriginalHeight[key] = c.constant
        }
    }
    navBar.isHidden = true
    navBar.alpha = 0
    for c in navBar.constraints where c.firstAttribute == .height {
        c.constant = 0
    }
}

private func restoreNavBars() {
    for vc in decoratedVCs(logPrefix: "restore") {
        guard let navBar = kvc(vc, "navigationBar") as? UIView else { continue }
        navBar.isHidden = false
        navBar.alpha = 1
        if let h = navBarOriginalHeight[ObjectIdentifier(navBar)] {
            for c in navBar.constraints where c.firstAttribute == .height {
                c.constant = h
            }
        }
        call(vc, "updateVerticalConstraints")
    }
    navBarOriginalHeight.removeAll()
}

final class DockGoSwizzle: NSObject {
    @objc func dockgo_updateVerticalConstraints() {
        // After same-class exchange this selector holds the original
        // implementation on the host class.
        safely("swizzle original") { self.dockgo_updateVerticalConstraints() }
        safely("swizzle hide navBar") {
            guard DockGoSettings.shared.hideOfficial else { return }
            let vc = unsafeBitCast(self, to: UIViewController.self)
            hideNavBar(of: vc)
        }
    }
}

private var originalHideCollapsedDock: Bool?
private var originalLaunchMaximizedSuite: Bool?
private var originalLaunchMaximizedStandard: Bool?
private func appGroupDefaults() -> UserDefaults? {
    for clsName in ["LCSharedUtils", "LCUtils"] {
        guard let cls = NSClassFromString(clsName) as? NSObject.Type else {
            dgLog("appGroup: \(clsName) class missing"); continue
        }
        guard cls.responds(to: Selector("appGroupID")) else {
            dgLog("appGroup: \(clsName).appGroupID selector missing"); continue
        }
        var gid: String?
        safely("appGroupID \(clsName)") {
            gid = dockGoSafePerform(cls, Selector("appGroupID")) as? String
        }
        dgLog("appGroup: \(clsName).appGroupID -> \(gid ?? "nil")")
        if let gid, !gid.isEmpty, let suite = UserDefaults(suiteName: gid) {
            return suite
        }
    }
    if let cls = NSClassFromString("NSUserDefaults") as? NSObject.Type,
       cls.responds(to: Selector("lcSharedDefaults")) {
        var defaults: UserDefaults?
        safely("lcSharedDefaults") {
            defaults = dockGoSafePerform(cls, Selector("lcSharedDefaults")) as? UserDefaults
        }
        if let defaults { return defaults }
        dgLog("appGroup: lcSharedDefaults returned nil/non-defaults")
    } else {
        dgLog("appGroup: NSUserDefaults.lcSharedDefaults selector missing")
    }
    return nil
}

/// Config route: LCHideCollapsedDock (appGroup suite, AppStorage ->
/// immediate) + LCLaunchMultitaskMaximized (suite + standard, read
/// when a window is created). Originals recorded, restored on off.
private func applyOfficialConfig() {
    let hide = DockGoSettings.shared.hideOfficial
    guard let suite = appGroupDefaults() else {
        dgLog("appGroup defaults not found, config hide skipped")
        return
    }
    if hide {
        if originalHideCollapsedDock == nil {
            originalHideCollapsedDock = suite.object(forKey: "LCHideCollapsedDock") as? Bool ?? false
        }
        if suite.bool(forKey: "LCHideCollapsedDock") != true {
            suite.set(true, forKey: "LCHideCollapsedDock")
            dgLog("config LCHideCollapsedDock=true (was \(originalHideCollapsedDock ?? false))")
        }
        if originalLaunchMaximizedSuite == nil {
            originalLaunchMaximizedSuite = suite.object(forKey: "LCLaunchMultitaskMaximized") as? Bool ?? false
        }
        if suite.bool(forKey: "LCLaunchMultitaskMaximized") != true {
            suite.set(true, forKey: "LCLaunchMultitaskMaximized")
            dgLog("config suite LCLaunchMultitaskMaximized=true")
        }
        let standard = UserDefaults.standard
        if originalLaunchMaximizedStandard == nil {
            originalLaunchMaximizedStandard = standard.object(forKey: "LCLaunchMultitaskMaximized") as? Bool ?? false
        }
        if standard.bool(forKey: "LCLaunchMultitaskMaximized") != true {
            standard.set(true, forKey: "LCLaunchMultitaskMaximized")
            dgLog("config standard LCLaunchMultitaskMaximized=true")
        }
    } else {
        if let original = originalHideCollapsedDock {
            suite.set(original, forKey: "LCHideCollapsedDock")
            originalHideCollapsedDock = nil
            dgLog("config LCHideCollapsedDock restored \(original)")
        }
        if let original = originalLaunchMaximizedSuite {
            suite.set(original, forKey: "LCLaunchMultitaskMaximized")
            originalLaunchMaximizedSuite = nil
            dgLog("config suite LCLaunchMultitaskMaximized restored \(original)")
        }
        if let original = originalLaunchMaximizedStandard {
            UserDefaults.standard.set(original, forKey: "LCLaunchMultitaskMaximized")
            originalLaunchMaximizedStandard = nil
            dgLog("config standard LCLaunchMultitaskMaximized restored \(original)")
        }
    }
}

private var loggedTopSubviews = false
private func enforceOfficialHidden() {
    verifyHostSelectorsOnce()
    safely("enforce config") { applyOfficialConfig() }
    guard DockGoSettings.shared.hideOfficial else { return }
    // Official dock: collapse via manager (memory state, no config
    // key), only selectors verified to exist.
    safely("enforce dock manager") {
        guard let cls = NSClassFromString("MultitaskDockManager") as? NSObject.Type,
              cls.responds(to: Selector("shared")) else {
            dgLog("enforce: MultitaskDockManager.shared missing"); return
        }
        var manager: AnyObject?
        safely("dock manager shared") { manager = dockGoSafePerform(cls, Selector("shared")) }
        guard let manager, manager is NSObject else {
            dgLog("enforce: dock manager instance nil"); return
        }
        if manager.responds(to: Selector("isCollapsed")) {
            if kvcBool(manager, "isCollapsed") == false {
                if manager.responds(to: Selector("setIsCollapsed:")) {
                    dockGoSafeSetValue(manager, NSNumber(value: true), "isCollapsed" as NSString)
                    dgLog("official dock collapsed via manager")
                } else {
                    dgLog("enforce: setIsCollapsed: missing, cannot collapse")
                }
                call(manager, "notifyDockCollapseChanged")
            }
        } else {
            dgLog("enforce: manager isCollapsed selector missing")
        }
        if manager.responds(to: Selector("hostingController")) {
            var hosting: AnyObject?
            safely("dock hostingController") { hosting = kvc(manager, "hostingController") as AnyObject? }
            if let hosting, let view = kvc(hosting, "view") as? UIView, !view.isHidden {
                view.isHidden = true
                view.alpha = 0
                dgLog("official dock hosting view hidden")
            }
        } else {
            dgLog("enforce: manager hostingController selector missing")
        }
    }
    if !loggedTopSubviews {
        loggedTopSubviews = true
        safely("log top subviews") {
            for (i, win) in hostWindows().enumerated() {
                let names = win.subviews.prefix(20).map { String(describing: type(of: $0)) }
                dgLog("host window[\(i)] top subviews: \(names.joined(separator: ","))")
            }
        }
    }
    // Top bar: maximize (verified setter) + host layout + direct hide.
    safely("enforce top bars") {
        for (i, vc) in decoratedVCs(logPrefix: "enforce").enumerated() {
            let maximized = kvcBool(vc, "isMaximized")
            dgLog("enforce vc[\(i)] isMaximized=\(String(describing: maximized))")
            if maximized == false, vc.responds(to: Selector("setIsMaximized:")) {
                dockGoSafeSetValue(vc, NSNumber(value: true), "isMaximized" as NSString)
                dgLog("enforce vc[\(i)] set isMaximized=true")
            }
            call(vc, "updateVerticalConstraints")
            hideNavBar(of: vc)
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
        dgLog("DockGo 1.0.4 controller start hideOfficial=\(settings.hideOfficial)")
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
    private var pollInFlight = false
    private func poll() {
        guard window != nil, handle != nil, countLabel != nil, bar != nil else {
            dgLog("poll skipped: overlay not ready"); return
        }
        guard !pollInFlight else { dgLog("poll skipped: previous poll in flight"); return }
        pollInFlight = true
        defer { pollInFlight = false }
        pollCount += 1
        let n = pollCount
        // Every step logged + @try, so a crash leaves the exact
        // step in dockgo.log.
        dgLog("poll #\(n) begin hideOfficial=\(settings.hideOfficial)")
        safely("poll #\(n) enforce") { enforceOfficialHidden() }
        dgLog("poll #\(n) enforce done")
        var apps: [RunningApp] = []
        safely("poll #\(n) runningApps") { apps = runningApps(logPrefix: "poll #\(n)") }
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
        safely("rebuildBar runningApps") { [self] in currentApps = runningApps(logPrefix: "rebuildBar") }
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
        guard let targetVC = target.vc else {
            dgLog("switch skipped: target vc gone \(target.bundleId)"); collapse(); return
        }
        for app in currentApps where app.vc !== targetVC && app.isVisible {
            if let vc = app.vc { call(vc, "minimizeWindow") }
        }
        safely("switch bring to front") {
            targetVC.view.isHidden = false
            targetVC.view.alpha = 1
            targetVC.view.superview?.bringSubviewToFront(targetVC.view)
        }
        dgLog("switch to \(target.bundleId)")
        collapse()
    }

    @objc private func homeTapped() {
        safely("home runningApps") { for app in runningApps(logPrefix: "home") where app.isVisible { if let vc = app.vc { call(vc, "minimizeWindow") } } }
        dgLog("home: minimize all")
        collapse()
    }

    @objc private func homeLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        safely("closeAll runningApps") { for app in runningApps(logPrefix: "closeAll") { if let vc = app.vc { call(vc, "closeWindow") } } }
        dgLog("home long press: close all")
        collapse()
    }

    @objc private func plusTapped() {
        collapseTimer?.invalidate()
        showPicker()
    }

    // MARK: Picker

    private func showPicker() {
        let models = hostModels(logPrefix: "picker")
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
            if s.hideOfficial {
                safely("toggle installSwizzle") { installSwizzle() }
                safely("toggle enforce") { enforceOfficialHidden() }
            } else {
                safely("toggle restore config") { applyOfficialConfig() }
                safely("toggle restore navBars") { restoreNavBars() }
            }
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
