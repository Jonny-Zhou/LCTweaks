//
//  ZCJIT.swift
//  ZCJIT
//
//  Built-in JIT module payload (2.0.0.19 trial). This framework is
//  seeded into Documents/Tweaks as a removable module: TweakLoader
//  loads it into the host and guest processes, where it must stay
//  inert — nothing here runs at load time. The engine only runs
//  when LiveProcess executes the ZCJITMain payload entry in its
//  own helper process, attaching StikJIT to the target PID the
//  host spawner asked for.
//

import Foundation
import StikJIT

private let zcJITSerialQueue = DispatchQueue(label: "app.reiko.zcontainer.jitbuiltin.serial", qos: .userInitiated)

private func zcSanitize(_ line: String) -> String {
    var s = line.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.count > 240 {
        s = String(s.prefix(240)) + "..."
    }
    if s.contains("BEGIN CERTIFICATE") || s.contains("BEGIN PRIVATE KEY") || s.contains("HostPrivateKey") {
        return "[redacted sensitive line]"
    }
    return s
}

private func zcStageName(_ stage: StikJIT.PreparationStage) -> String {
    switch stage {
    case .checkingReachability:
        return "checking_reachability"
    case .checkingDDI:
        return "checking_ddi"
    case .downloadingDDI(let fraction, let status):
        return "downloading_ddi (\(Int((fraction * 100).rounded()))%: \(status))"
    case .mountingDDI(let fraction):
        return "mounting_ddi (\(Int((fraction * 100).rounded()))%)"
    case .verifyingDDI:
        return "verifying_ddi"
    case .ready:
        return "ready"
    @unknown default:
        return "unknown"
    }
}

/// Whether a failure reads as the loopback path still
/// warming up (VPN not routing yet, device services not
/// answering, a socket reset mid-handshake) rather than a
/// real refusal. Those retry; pairing and script errors
/// do not.
private func zcIsTransient(_ message: String) -> Bool {
    let text = message.lowercased()
    let needles = [
        "connection refused", "connectionrefused", "connection reset", "connectionreset",
        "timed out", "timedout", "timeout", "unreachable", "no route",
        "device socket", "socket io failed", "not ready", "not mounted",
        "temporarily", "try again",
    ]
    return needles.contains { text.contains($0) }
}

private func zcIsTransient(_ error: Error) -> Bool {
    if let stikError = error as? StikJITError {
        switch stikError {
        case .deviceNotReady, .ddiNotMounted, .debugProxyUnavailable:
            return true
        case .device(_, _, let message):
            return zcIsTransient(message)
        case .pairingFile, .scriptUnavailable, .customScript, .scriptExecution,
             .ddiDownload, .ddiFilesMissing, .txmDetectionUnavailable:
            return false
        }
    }
    return zcIsTransient(error.localizedDescription)
}

private func zcPostAttached(pid: Int32) {
    let name = CFNotificationName("app.reiko.zcontainer.jitbuiltin.attached.\(pid)" as CFString)
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, nil, nil, true)
}

/// Wraps an interactive JIT script so a successful vAttach is
/// reported through the progress log as __ZC_ATTACHED_OK__, which
/// the payload turns into the Darwin attached notification the
/// host spawner waits for. The wrapper also supplies the
/// hasTXM()/resume_app()/take_screenshot() helpers StikDebug
/// scripts expect, with the real TXM state prepareDevice found.
private func zcWrapInteractiveScript(_ rawSource: String, hasTXM: Bool) -> StikJIT.Script {
    var body = rawSource
    if body.hasPrefix("\u{FEFF}") {
        body.removeFirst()
    }
    let shim = """
    if (typeof hasTXM !== 'function') {
        globalThis.hasTXM = function() { return \(hasTXM ? "true" : "false"); };
    }
    if (typeof resume_app !== 'function') {
        globalThis.resume_app = function() { return "OK"; };
    }
    if (typeof take_screenshot !== 'function') {
        globalThis.take_screenshot = function() { return ""; };
    }
    (function() {
        const __zcOrigSend = send_command;
        let __zcAttachedNotified = false;
        let __zcSawVAttach = false;
        globalThis.send_command = function(cmd) {
            const res = __zcOrigSend(cmd);
            if (typeof cmd === 'string') {
                const __trimmedCmd = cmd.trim();
                const __lowerCmd = __trimmedCmd.toLowerCase();
                if (__lowerCmd.indexOf('vattach;') === 0) {
                    __zcSawVAttach = true;
                    if (typeof res !== 'string' || res.length === 0 || /^E[0-9a-fA-F]{2}(?:[;,].*)?$/.test(res)) {
                        throw new Error('vAttach failed: ' + (res || 'empty response'));
                    }
                    if (!__zcAttachedNotified) {
                        __zcAttachedNotified = true;
                        log('__ZC_ATTACHED_OK__');
                    }
                } else if (__trimmedCmd === 'c' || __lowerCmd.indexOf('vcont;') === 0) {
                    if (!__zcAttachedNotified && !__zcSawVAttach) {
                        __zcAttachedNotified = true;
                        log('__ZC_ATTACHED_OK__');
                    }
                    if (typeof res !== 'string' || res.length === 0) {
                        throw new Error('Debug connection closed on ' + __trimmedCmd);
                    }
                    if (/^[WX][0-9a-fA-F]{2}/.test(res)) {
                        throw new Error('Target process exited (' + res + ')');
                    }
                    if (/^E[0-9a-fA-F]{2}(?:[;,].*)?$/.test(res)) {
                        throw new Error('Debugserver error on ' + __trimmedCmd + ': ' + res);
                    }
                }
            }
            return res;
        };
    })();

    """
    return .customBase64(Data((shim + body).utf8).base64EncodedString())
}

private final class ZCJITAnchor {}

private func zcBundledScriptSource(named fileName: String) -> String? {
    // StikJIT.framework sits inside this framework's bundle, under
    // ZCJIT.framework/Frameworks; its scripts ride in its bundle.
    let fm = FileManager.default
    let ownBundle = Bundle(for: ZCJITAnchor.self)
    let candidates = [
        ownBundle.bundleURL.appendingPathComponent("Frameworks/StikJIT.framework/\(fileName)"),
        Bundle(identifier: "com.stik.StikJIT")?.url(forResource: fileName, withExtension: nil),
    ]
    for case let url? in candidates where fm.fileExists(atPath: url.path) {
        if let text = try? String(contentsOf: url, encoding: .utf8), !text.isEmpty {
            return text
        }
    }
    return nil
}

private final class ZCJITProgressWriter {
    private let progressURL: URL?
    private let lock = NSLock()
    private(set) var logs: [String] = []

    init(resultPath: String?) {
        if let resultPath, !resultPath.isEmpty {
            progressURL = URL(fileURLWithPath: resultPath + ".progress")
            try? FileManager.default.removeItem(at: progressURL!)
        } else {
            progressURL = nil
        }
    }

    func append(_ raw: String) {
        let line = zcSanitize(raw)
        guard !line.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        if logs.count >= 60 {
            logs.removeFirst()
        }
        logs.append(line)
        if let progressURL {
            let data = Data((line + "\n").utf8)
            if let handle = try? FileHandle(forWritingTo: progressURL) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                try? data.write(to: progressURL)
            }
        }
    }
}

private func zcWriteResult(_ result: [String: Any], resultPath: String?) {
    guard let resultPath, !resultPath.isEmpty,
          let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) else {
        return
    }
    try? data.write(to: URL(fileURLWithPath: resultPath), options: .atomic)
}

private func zcComplete(result: [String: Any], success: Bool, errorMessage: String?) -> Int32 {
    guard let handlerClass = NSClassFromString("LiveProcessHandler") as? NSObject.Type,
          let context = handlerClass.perform(NSSelectorFromString("extensionContext"))?.takeUnretainedValue() as? NSExtensionContext else {
        return success ? 0 : 1
    }
    if success {
        let item = NSExtensionItem()
        item.userInfo = result
        let flushed = DispatchSemaphore(value: 0)
        context.completeRequest(returningItems: [item]) { _ in
            flushed.signal()
        }
        _ = flushed.wait(timeout: .now() + 3)
        return 0
    }
    var userInfo: [String: Any] = ["zcJITResult": result]
    userInfo[NSLocalizedDescriptionKey] = errorMessage ?? "Built-in JIT failed."
    context.cancelRequest(withError: NSError(domain: "ZCJIT", code: 1, userInfo: userInfo))
    return 1
}

private func zcRunPayload(appInfo: [String: Any]) -> Int32 {
    let resultPath = appInfo["resultPath"] as? String
    let writer = ZCJITProgressWriter(resultPath: resultPath)

    func fail(_ message: String, stage: String) -> Int32 {
        writer.append("[error] \(message)")
        let result: [String: Any] = [
            "success": false,
            "error": message,
            "stage": stage,
            "logs": writer.logs,
        ]
        zcWriteResult(result, resultPath: resultPath)
        return zcComplete(result: result, success: false, errorMessage: message)
    }

    guard #available(iOS 17.4, *) else {
        return fail("StikJIT 需要 iOS 17.4 或更高版本。", stage: "unsupported_ios")
    }

    let prepareOnly = (appInfo["prepareOnly"] as? NSNumber)?.boolValue ?? false
    let targetPID = Int32((appInfo["targetPID"] as? NSNumber)?.intValue ?? 0)
    guard prepareOnly || targetPID > 0 else {
        return fail("StikJIT 目标 PID 无效。", stage: "bad_pid")
    }
    guard let pairingPath = appInfo["pairingPath"] as? String, !pairingPath.isEmpty,
          FileManager.default.fileExists(atPath: pairingPath) else {
        return fail("未找到配对文件。请先在 SideStore 里完成配对，或在 JIT 设置页导入配对文件。", stage: "pairing_missing")
    }
    guard let ddiDir = appInfo["ddiDir"] as? String, !ddiDir.isEmpty else {
        return fail("StikJIT DDI 目录缺失。", stage: "ddi_dir_missing")
    }
    let ddiURL = URL(fileURLWithPath: ddiDir, isDirectory: true)
    try? FileManager.default.createDirectory(at: ddiURL, withIntermediateDirectories: true)

    let scriptBase64 = (appInfo["scriptBase64"] as? String) ?? ""
    let forceScript = (appInfo["forceScript"] as? NSNumber)?.boolValue ?? false
    let wantsInteractive = !scriptBase64.isEmpty || forceScript

    let ddiPaths = DDIPaths.default(in: ddiURL)
    // The RemotePairing port is picked per boot; discover it
    // rather than trusting the old fixed 49152 (the same
    // Bonjour discovery StikDebug and Husk run).
    let config = StikJIT.Configuration(automaticallyDiscoverRSDPort: true, connectionTimeout: 5)

    var lastStage = "init"
    var resolvedTXM = StikJIT.isTXMPresent ?? false

    // Readiness with loopback retry, on StikDebug's pattern:
    // the loopback VPN and the device services take a moment
    // to answer after they start, so a refused or reset
    // connection is retried on a short backoff inside a
    // bounded window instead of failing the launch.
    func prepareWithRetry() -> StikJIT.JITReadiness {
        let delays: [TimeInterval] = [0.6, 1.5, 3, 5, 5]
        var attempt = 0
        while true {
            let readiness = StikJIT.prepareDevice(pairingFile: URL(fileURLWithPath: pairingPath), paths: ddiPaths, configuration: config) { stage in
                lastStage = zcStageName(stage)
                writer.append("[stage] \(lastStage)")
            }
            switch readiness {
            case .ready:
                return readiness
            case .unreachable(let reason), .preparationFailed(let reason):
                guard attempt < delays.count, zcIsTransient(reason) else {
                    return readiness
                }
                writer.append("[retry] prepare attempt \(attempt + 1) failed (\(zcSanitize(reason))); retrying")
                Thread.sleep(forTimeInterval: delays[attempt])
                attempt += 1
            @unknown default:
                return readiness
            }
        }
    }

    if prepareOnly {
        // Warm-up: reachability, DDI download/mount and
        // pairing validation only, so the first real attach
        // starts from a ready device (StikDebug starts its
        // tunnel on appear for the same reason).
        switch prepareWithRetry() {
        case .ready:
            writer.append("[warmup] device ready")
            let result: [String: Any] = ["success": true, "error": "", "stage": "warmup_ready", "logs": writer.logs]
            zcWriteResult(result, resultPath: resultPath)
            return zcComplete(result: result, success: true, errorMessage: nil)
        case .unreachable(let reason), .preparationFailed(let reason):
            return fail(reason, stage: lastStage)
        @unknown default:
            return fail("StikJIT 准备状态未知。", stage: lastStage)
        }
    }

    if wantsInteractive {
        // Resolve the real TXM state (and warm the DDI) before
        // wrapping the script, so hasTXM() is never a guess.
        switch prepareWithRetry() {
        case .ready(let securityState):
            resolvedTXM = securityState.isTXMPresent ?? StikJIT.isTXMPresent ?? (ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26)
        case .unreachable(let reason):
            return fail(reason, stage: lastStage)
        case .preparationFailed(let reason):
            return fail(reason, stage: lastStage)
        @unknown default:
            return fail("StikJIT 准备状态未知。", stage: lastStage)
        }
    }

    let script: StikJIT.Script
    let isInteractive: Bool
    if !scriptBase64.isEmpty {
        if let data = Data(base64Encoded: scriptBase64, options: .ignoreUnknownCharacters),
           let source = String(data: data, encoding: .utf8), !source.isEmpty {
            script = zcWrapInteractiveScript(source, hasTXM: resolvedTXM)
        } else {
            script = .customBase64(scriptBase64)
        }
        isInteractive = true
    } else if forceScript {
        if let source = zcBundledScriptSource(named: "universal.js") {
            script = zcWrapInteractiveScript(source, hasTXM: resolvedTXM)
        } else {
            script = .universal
        }
        isInteractive = true
    } else {
        script = .universal
        isInteractive = false
    }

    var didNotifyAttach = false
    // Attach attempts: a transient failure before the attach
    // lands (tunnel reset, DDI dropped, proxy not up yet)
    // retries the whole prepare+attach on a short backoff,
    // as StikDebug's tunnel retry does. Once attached, the
    // session is live and its end is not a failure to retry.
    let attachDelays: [TimeInterval] = [1.5, 3]
    var attachAttempt = 0
    while true {
        do {
            try StikJIT.enableJIT(
                targetPID: targetPID,
                pairingFile: URL(fileURLWithPath: pairingPath),
                ddiPaths: ddiPaths,
                configuration: config,
                script: script,
                forceScript: isInteractive,
                preparationProgress: { stage in
                    lastStage = zcStageName(stage)
                    writer.append("[stage] \(lastStage)")
                },
                progress: { line in
                    if isInteractive && !didNotifyAttach {
                        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        let lower = trimmed.lowercased()
                        if trimmed == "__ZC_ATTACHED_OK__"
                            || lower.contains("attached to pid")
                            || lower.contains("waiting for brk")
                            || lower.contains("waiting for breakpoint") {
                            didNotifyAttach = true
                            zcPostAttached(pid: targetPID)
                            if trimmed == "__ZC_ATTACHED_OK__" {
                                return
                            }
                        }
                    }
                    writer.append(line)
                }
            )
            if !didNotifyAttach {
                zcPostAttached(pid: targetPID)
            }
            let result: [String: Any] = [
                "success": true,
                "error": "",
                "stage": "completed",
                "scriptMode": isInteractive ? "interactive_script" : "attach_only",
                "attempts": attachAttempt + 1,
                "logs": writer.logs,
            ]
            zcWriteResult(result, resultPath: resultPath)
            return zcComplete(result: result, success: true, errorMessage: nil)
        } catch {
            if !didNotifyAttach, attachAttempt < attachDelays.count, zcIsTransient(error) {
                writer.append("[retry] attach attempt \(attachAttempt + 1) failed (\(zcSanitize(error.localizedDescription))); retrying")
                Thread.sleep(forTimeInterval: attachDelays[attachAttempt])
                attachAttempt += 1
                _ = prepareWithRetry()
                continue
            }
            var message = error.localizedDescription
            if message.contains("Timed out") || message.contains("Connection refused") || message.contains("unreachable") || message.contains("10.7.0.1") {
                message += "\n\n请确认 LocalDevVPN 已连接（10.7.0.1 回环可用）且开发者模式已开启。"
            }
            return fail(message, stage: lastStage)
        }
    }
}

@_cdecl("ZCJITMain")
public func zcJITMain(_ argc: Int32, _ argv: UnsafeMutableRawPointer?, _ envp: UnsafeMutableRawPointer?, _ apple: UnsafeMutableRawPointer?) -> Int32 {
    guard let handlerClass = NSClassFromString("LiveProcessHandler") as? NSObject.Type,
          let appInfo = handlerClass.perform(NSSelectorFromString("retrievedAppInfo"))?.takeUnretainedValue() as? [String: Any] else {
        return 1
    }
    // StikJIT blocks for the whole session; keep the extension's
    // main run loop alive on this thread while the serial queue
    // does the work, like the payload host expects.
    var exitCode: Int32 = 1
    var finished = false
    zcJITSerialQueue.async {
        exitCode = zcRunPayload(appInfo: appInfo)
        DispatchQueue.main.async {
            finished = true
            CFRunLoopStop(CFRunLoopGetMain())
        }
    }
    while !finished {
        CFRunLoopRunInMode(.defaultMode, 30, false)
    }
    return exitCode
}
