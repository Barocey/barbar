// Mac'ten okunan bilgiler: masaüstleri, işlemci, ses, Wi-Fi, pil.
import AppKit
import CoreAudio
import AudioToolbox
import CoreWLAN
import IOKit.ps
import IOKit.pwr_mgt

struct Desk: Equatable { let id: Int; let isFullscreen: Bool
    var pid: pid_t = 0; var name = "" }   // yalnızca tam ekran uygulamalarda dolu
struct DisplayDesks: Equatable { var all: [Desk] = []; var current = 0
    var normal: [Desk] { all.filter { !$0.isFullscreen } }
    var inFullscreen: Bool { all.first { $0.id == current }?.isFullscreen ?? false }
}

/// Apple masaüstleri için resmî bir yol sunmuyor; işlevler bulunamazsa boş döner, çubuk çökmez.
enum Spaces {
    private typealias ConnFn = @convention(c) () -> Int32
    private typealias CopyFn = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private static let lib = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    private static let conn = dlsym(lib, "SLSMainConnectionID").map { unsafeBitCast($0, to: ConnFn.self) }
    private static let copy = dlsym(lib, "SLSCopyManagedDisplaySpaces").map { unsafeBitCast($0, to: CopyFn.self) }

    static func read() -> [String: DisplayDesks] {
        guard let conn, let copy, let list = copy(conn())?.takeRetainedValue() as? [[String: Any]] else { return [:] }
        var out: [String: DisplayDesks] = [:]
        for d in list {
            guard let key = d["Display Identifier"] as? String else { continue }
            let all = (d["Spaces"] as? [[String: Any]] ?? []).compactMap { s -> Desk? in
                guard let id = s["ManagedSpaceID"] as? Int else { return nil }
                let tiles = (s["TileLayoutManager"] as? [String: Any])?["TileSpaces"] as? [[String: Any]] ?? []
                return Desk(id: id, isFullscreen: (s["type"] as? Int ?? 0) != 0,
                            pid: pid_t(tiles.first?["pid"] as? Int ?? s["pid"] as? Int ?? 0),
                            name: tiles.compactMap { $0["appName"] as? String }.joined(separator: t(" ve ", " and ")))
            }
            out[key] = DisplayDesks(all: all, current: (d["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int ?? 0)
        }
        return out
    }

    static let ownEvent: Int64 = 0xBA2BA2   // Barbar'ın kendi bastığı tuşların işareti
    private static var job = 0   // yeni bir tıklama, süren geçişin yerini alır

    /// Hedefe varana kadar Control + ok tuşuna basar (Mac'in kendi masaüstü kısayolu).
    /// Her adımda gerçekten geçildiğini bekler; tuşlara arka arkaya basınca Mac bazılarını atlıyor.
    static func go(to target: Int, display: String) {
        let ask = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        guard AXIsProcessTrustedWithOptions(ask) else { return }
        job += 1
        // Uzaktaki tam ekran uygulamaya, aradaki masaüstlerinden geçmeden doğrudan git.
        if let d = desks(read(), display), let to = d.all.firstIndex(where: { $0.id == target }),
           let from = d.all.firstIndex(where: { $0.id == d.current }), abs(to - from) > 1,
           d.all[to].isFullscreen, d.all.filter({ $0.pid == d.all[to].pid }).count == 1,
           let url = NSRunningApplication(processIdentifier: d.all[to].pid)?.bundleURL {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
            let j = job
            waitForChange(from: d.current, display: display, polls: 30) { _ in
                step(to: target, display: display, job: j, triesLeft: 3)
            }
            return
        }
        step(to: target, display: display, job: job, triesLeft: 3)
    }

    private static func step(to target: Int, display: String, job j: Int, triesLeft: Int) {
        guard j == job, triesLeft > 0, let d = desks(read(), display),
              let from = d.all.firstIndex(where: { $0.id == d.current }),
              let to = d.all.firstIndex(where: { $0.id == target }), from != to else { return }
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: to > from ? 124 : 123, keyDown: down)
            e?.flags = [.maskControl, .maskSecondaryFn]
            e?.setIntegerValueField(.eventSourceUserData, value: ownEvent)
            e?.post(tap: .cghidEventTap)
        }
        waitForChange(from: d.current, display: display, polls: 20) { moved in
            step(to: target, display: display, job: j, triesLeft: moved ? 3 : triesLeft - 1)
        }
    }

    private static func waitForChange(from old: Int, display: String, polls: Int, _ done: @escaping (Bool) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if desks(read(), display)?.current != old {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { done(true) }
            } else if polls == 0 { done(false) }
            else { waitForChange(from: old, display: display, polls: polls - 1, done) }
        }
    }

    /// "Ekranların ayrı masaüstleri" kapalıysa Mac tek listeyi "Main" adıyla verir.
    static func desks(_ all: [String: DisplayDesks], _ display: String) -> DisplayDesks? { all[display] ?? all["Main"] }
}

/// Mac'in kendi menü çubuğunu görünmez yapar ya da geri getirir. Kalıcı ayar değildir.
enum OldMenu {
    private typealias ConnFn = @convention(c) () -> Int32
    private typealias AlphaFn = @convention(c) (Int32, Double, Double, Float) -> Int32
    private static let lib = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    private static let conn = dlsym(lib, "SLSMainConnectionID").map { unsafeBitCast($0, to: ConnFn.self) }
    private static let alpha = dlsym(lib, "SLSSetMenuBarInsetAndAlpha").map { unsafeBitCast($0, to: AlphaFn.self) }
    static func set(visible: Bool) {
        guard let conn, let alpha else { return }
        _ = alpha(conn(), 0, 1, visible ? 1 : 0)
    }
}

extension NSScreen {
    var uuid: String? {
        guard let n = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let u = CGDisplayCreateUUIDFromDisplayID(n)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, u) as String
    }
}

final class CPU {
    private var last: (busy: UInt64, total: UInt64)?
    private let host = mach_host_self()
    func read() -> Int? {
        var info = host_cpu_load_info()
        var n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n) }
        }
        guard ok == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks
        let busy = UInt64(t.0) + UInt64(t.1) + UInt64(t.3), total = busy + UInt64(t.2)
        defer { last = (busy, total) }
        guard let l = last, total > l.total, busy >= l.busy else { return nil }
        return Int((Double(busy - l.busy) / Double(total - l.total) * 100).rounded())
    }
}

/// İşlemci sıcaklığı: çekirdek sensörlerinin ortalaması.
final class Heat {
    private let queue = DispatchQueue(label: "barbar.isi", qos: .utility)
    private var keys: [String]?
    private var reading = false   // yalnızca ana kuyrukta değişir

    func read(_ done: @escaping (Int?) -> Void) {
        if reading { return }
        reading = true
        queue.async {
            if self.keys == nil { self.keys = Self.findKeys() }
            let v = (self.keys ?? []).compactMap { k -> Double? in
                var x = 0.0
                return smc_read(k, &x) && x > 15 && x < 125 ? x : nil   // kapalı sensörler anlamsız değer verir
            }
            let avg = v.isEmpty ? nil : Int((v.reduce(0, +) / Double(v.count)).rounded())
            DispatchQueue.main.async { self.reading = false; done(avg) }
        }
    }
    private static func findKeys() -> [String] {
        guard smc_open() else { return [] }
        var k = [CChar](repeating: 0, count: 5)
        return (0..<smc_key_count()).compactMap { i in
            guard smc_key_at(i, &k) else { return nil }
            let n = String(cString: k)
            return n.hasPrefix("Tp") || n.hasPrefix("Te") ? n : nil
        }
    }
}

enum Watching {
    /// Uygulama ekranın kapanmasını engelliyorsa video oynatıyordur; oyunlar da kategorisinden anlaşılır.
    static func videoOrGame(pid: pid_t) -> Bool {
        if let u = NSRunningApplication(processIdentifier: pid)?.bundleURL,
           let c = Bundle(url: u)?.infoDictionary?["LSApplicationCategoryType"] as? String, c.contains("games") { return true }
        var ref: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&ref) == kIOReturnSuccess,
              let all = ref?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        return all.contains { owner, list in
            list.contains { a in
                let type = a[kIOPMAssertionTypeKey] as? String ?? ""
                guard type == kIOPMAssertPreventUserIdleDisplaySleep as String || type == "NoDisplaySleepAssertion" else { return false }
                return owner.int32Value == pid || (a["AssertionOnBehalfOfPID"] as? NSNumber)?.int32Value == pid
            }
        }
    }
}

enum Sound {
    private static func get<T>(_ obj: AudioObjectID, _ sel: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, _ v: T) -> T? {
        var a = AudioObjectPropertyAddress(mSelector: sel, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var out = v, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(obj, &a, 0, nil, &size, &out) == noErr ? out : nil
    }
    /// nil: aygıtın ses ayarı yok (bazı HDMI monitörler). 0: sessiz.
    static func read() -> Int? {
        guard let dev = get(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, AudioObjectID(0)),
              let v = get(dev, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput, Float32(0)) else { return nil }
        if get(dev, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput, UInt32(0)) == 1 { return 0 }
        return Int((v * 100).rounded())
    }
}

enum Wifi {
    static func connected() -> Bool {
        guard let i = CWWiFiClient.shared().interface(), i.powerOn() else { return false }
        return i.rssiValue() != 0
    }
}

enum Battery {
    struct State: Equatable { let percent: Int, plugged: Bool }
    static func read() -> State? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for s in list {
            guard let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let c = d[kIOPSCurrentCapacityKey] as? Int, let m = d[kIOPSMaxCapacityKey] as? Int, m > 0 else { continue }
            return State(percent: c * 100 / m, plugged: d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}
