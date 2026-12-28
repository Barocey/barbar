// Barbar: Mac için kişisel üst çubuk.
import AppKit
import SwiftUI
import Combine
import ServiceManagement

final class BarHost: NSHostingView<BarView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// macOS görünür olan pencereleri menü çubuğunun altına iter; Barbar en üstte kalmalı.
final class BarPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = Model()
    var shown: AnyCancellable?
    var panels: [(display: String, notch: Bool, panel: NSPanel)] = []
    lazy var keys = KeyPicker(model: model) { [unowned self] in updateVisibility() }

    func applicationDidFinishLaunching(_ n: Notification) {
        model.refreshApp(); model.refreshStats(); model.refreshDesks()
        SettingsWindow.installMenu()
        shown = Settings.shared.$hidden.dropFirst().sink { _ in self.model.readAllSoon() }
        buildPanels(); keys.start();
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in self.refreshDesks() }
        ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { _ in self.model.refreshApp() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            self.model.refreshDesks(); self.buildPanels()
        }
        var n = 0
        let t = Timer(timeInterval: 1, repeats: true) { _ in
            self.model.refreshStats()
            n += 1   // geçişler zaten anında bildirilir; bu, yeni eklenen masaüstü ve açılan video için
            if n % 3 == 0 { self.refreshDesks(); self.keys.start() }
        }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        let m = Timer(timeInterval: 0.2, repeats: true) { _ in self.yieldToMenu() }
        m.tolerance = 0.05
        RunLoop.main.add(m, forMode: .common)
    }

    /// Mac'in kendi menü çubuğu otomatik gizleniyor mu?
    var menuHidden: Bool { CFPreferencesCopyAppValue("_HIHideMenuBar" as CFString, kCFPreferencesAnyApplication) as? Bool ?? false }
    var builtHidden = false

    func refreshDesks() {
        model.refreshDesks()
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        if menuHidden != builtHidden { buildPanels() } else { updateVisibility() }
        showOldMenu()   // Mac ekran değişince ayarı sıfırlayabiliyor
    }

    /// Her ekrana bir çubuk: menü çubuğu gizliyse en üste, görünüyorsa hemen altına.
    func buildPanels() {
        panels.forEach { $0.panel.close() }
        builtHidden = menuHidden
        panels = NSScreen.screens.compactMap { s in
            guard let id = s.uuid else { return nil }
            let h = builtHidden ? max(Style.barHeight, s.safeAreaInsets.top) : Style.barHeight
            let top = builtHidden ? s.frame.maxY : s.visibleFrame.maxY
            let p = BarPanel(contentRect: NSRect(x: s.frame.minX, y: top - h, width: s.frame.width, height: h),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isReleasedWhenClosed = false
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.level = Self.under; p.hidesOnDeactivate = false
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            let side = (s.auxiliaryTopLeftArea?.width ?? s.frame.width / 2) - 10
            let host = BarHost(rootView: BarView(model: model, display: id, sideWidth: side - 10))
            host.sizingOptions = []
            host.frame = NSRect(x: 10, y: 0, width: s.frame.width - 20, height: h)
            let box = NSView(frame: NSRect(x: 0, y: 0, width: s.frame.width, height: h))
            box.addSubview(host); p.contentView = box
            return (id, s.safeAreaInsets.top > 0, p)
        }
        updateVisibility()
    }

    /// Normalde fareyle açılan menü çubuğu Barbar'ın üstüne gelir. Tam ekranda ise Mac üst şeridi
    /// siyah menü penceresiyle kapladığı için Barbar onun üstüne çıkar.
    static let under = NSWindow.Level(NSWindow.Level.mainMenu.rawValue - 1), over = NSWindow.Level.statusBar
    var menuOpen: Set<String> = []        // eski menünün gösterildiği ekranlar
    var waiting: [String: Int] = [:]      // fare boş yerde kaç kez üst üste görüldü

    /// Eski menü normalde görünmez. Fare üstte, kutucukların DIŞINDA kısa süre beklerse gösterilir.
    func yieldToMenu() {
        let mouse = NSEvent.mouseLocation
        for s in NSScreen.screens {
            if menuOpen.isEmpty, waiting.isEmpty, abs(s.frame.maxY - mouse.y) > 40 { continue }   // fare yukarıda değil, iş yok
            guard let id = s.uuid else { continue }
            let here = s.frame.insetBy(dx: 0, dy: -1).contains(mouse), depth = s.frame.maxY - mouse.y
            if menuOpen.contains(id) {
                if !here || depth > 40, !popupOpen() { menuOpen.remove(id); showOldMenu(); updateVisibility() }
                continue
            }
            // Tam ekranda bütün şerit menüyü açar, masaüstünde yalnızca en üst kenar.
            let reach: CGFloat = model.desks(for: id).inFullscreen ? 37 : 1.5
            let w = model.widths[id] ?? [:], x = mouse.x - s.frame.minX
            let onPills = x < 14 + (w[0] ?? 0) || x > s.frame.width - 14 - (w[1] ?? 0)
            waiting[id] = here && depth <= reach && !onPills ? (waiting[id] ?? 0) + 1 : nil
            if waiting[id] ?? 0 >= 3 { waiting[id] = nil; menuOpen.insert(id); showOldMenu(); updateVisibility() }
        }
    }
    func showOldMenu() { OldMenu.set(visible: !builtHidden || !menuOpen.isEmpty) }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { SettingsWindow.shared.show(); return false }
    func applicationWillTerminate(_ n: Notification) { OldMenu.set(visible: true) }

    /// Açılmış bir menü varsa fare aşağıda olsa da menü çubuğu kapanmaz.
    func popupOpen() -> Bool {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return all.contains { $0[kCGWindowLayer as String] as? Int == NSWindow.Level.popUpMenu.rawValue }
    }

    /// Tam ekranda çentiğin yanındaki boş şeritte görünür; video, oyun ve çentiksiz ekranda gizlenir.
    /// Control ile masaüstü seçerken her zaman görünür.
    func updateVisibility() {
        for (id, notch, p) in panels {
            let d = model.desks(for: id)
            let pid = d.all.first { $0.id == d.current }?.pid ?? 0
            let hide = d.inFullscreen && model.mark?.display != id && (!notch || Watching.videoOrGame(pid: pid))
            let level = d.inFullscreen && !menuOpen.contains(id) ? Self.over : Self.under
            if p.level != level { p.level = level }
            if hide, p.isVisible { p.orderOut(nil) } else if !hide, !p.isVisible { p.orderFrontRegardless() }
        }
    }
}

if CommandLine.arguments.contains("--check") {
    var l = Level([10, 50, 80], slack: 3)
    let seen = [5, 11, 8, 6, 55, 48, 46, 95, 0].map { (x: Double) -> Int in l.update(x); return l.value }
    precondition(seen == [0, 1, 1, 0, 2, 2, 1, 3, 0], "renk basamakları bozuk: \(seen)")
    for (t, ok) in [("youtube.com", true), (" https://a.b/c?d=1 ", true), ("http://localhost:3000", true), ("", false),
                    ("merhaba", false), ("file:///etc/hosts", false), ("javascript:alert(1)", false), ("iki kelime.com", false)] {
        precondition((Shortcut.webURL(t) != nil) == ok, "adres denetimi: \(t)")
    }
    for h in RGB.presets.map(\.rgb.hex) + ["000000", "FFFFFF", "777777", "FF0000", "0000FF", "00FF00", "808000"] {
        let c = RGB(hex: h)!
        precondition(c.hex == h && RGB(c.color)?.hex == h, "renk dönüşümü: \(h)")
        precondition(c.contrast(c.ink) >= 4.5, "yazı okunmuyor: \(h)")
    }
    precondition(RGB(hex: "mavi") == nil && RGB(hex: "12345") == nil)
    for i in Shortcut.icons + Item.allCases.map(\.icon) { precondition(NSImage(systemSymbolName: i, accessibilityDescription: nil) != nil, "simge yok: \(i)") }
    let c = CPU(); _ = c.read(); Thread.sleep(forTimeInterval: 0.5)
    print("işlemci", c.read() as Any, "| ses", Sound.read() as Any, "| wifi", Wifi.connected(), "| pil", Battery.read() as Any)
    for s in NSScreen.screens { print("ekran", s.localizedName, s.frame, "kullanılabilir", s.visibleFrame, "çentik", s.safeAreaInsets.top, s.uuid ?? "-") }
    for (k, d) in Spaces.read() { print("masaüstleri", k, "normal:", d.normal.count, "toplam:", d.all.count, "tam ekranda:", d.inFullscreen) }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of: "--login") {   // --login on | off | (boş: durumu yaz)
    let me = SMAppService.mainApp, want = CommandLine.arguments.dropFirst(i + 1).first
    do { if want == "on" { try me.register() } else if want == "off" { try me.unregister() } } catch { print("hata:", error) }
    print("açılışta başlama:", me.status == .enabled ? "açık" : me.status == .requiresApproval ? "onay bekliyor" : "kapalı")
    exit(0)
}
if CommandLine.arguments.contains("--test-go") {   // masaüstü geçişini dener, sonra geri döner
    func wait(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
    let display = NSScreen.main?.uuid ?? "Main"
    func now() -> DisplayDesks { Spaces.desks(Spaces.read(), display) ?? DisplayDesks() }
    setbuf(stdout, nil)
    print("izin:", AXIsProcessTrusted()); guard AXIsProcessTrusted() else { exit(1) }
    let start = now(), ids = start.all.map(\.id), ends = [ids.first!, ids.last!]
    for target in ids + ends + ends + [start.current] {   // komşu geçişler ve uçtan uca atlamalar
        let from = now().current, t = Date()
        Spaces.go(to: target, display: display)
        while now().current != target, Date().timeIntervalSince(t) < 5 { wait(0.05) }
        let took = Date().timeIntervalSince(t); wait(1)
        print(ids.firstIndex(of: from)! + 1, "->", ids.firstIndex(of: target)! + 1, now().current == target ? "TAMAM" : "OLMADI", String(format: "%.1f sn", took))
    }
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of: "--test-y"), CommandLine.arguments.count > i + 2,   // --test-y x y: fareyi oraya götürüp 1,5 sn bekletir
   let x = Double(CommandLine.arguments[i + 1]), let y = Double(CommandLine.arguments[i + 2]) {
    func mv(_ y: Double) { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)?.post(tap: .cghidEventTap); usleep(16000) }
    mv(200); for v in stride(from: 80.0, through: y, by: -8) { mv(v) }
    for _ in 0..<20 { mv(y) }
    usleep(1_500_000); mv(300); exit(0)
}
if CommandLine.arguments.contains("--test-keys") {   // çalışan Barbar'a Control + ok basar, gerçekten seçiyor mu bakar
    func wait(_ t: Double) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
    func key(_ k: CGKeyCode, _ down: Bool, ctrl: Bool) {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: down)
        e?.flags = ctrl ? (k == 59 ? .maskControl : [.maskControl, .maskSecondaryFn]) : []
        e?.post(tap: .cghidEventTap); wait(0.05)
    }
    let display = NSScreen.main?.uuid ?? "Main"
    func now() -> Int { Spaces.desks(Spaces.read(), display)?.current ?? 0 }
    setbuf(stdout, nil)
    guard AXIsProcessTrusted() else { print("izin yok"); exit(1) }
    func order() -> [Int] { Spaces.desks(Spaces.read(), display)?.all.map(\.id) ?? [] }
    let ids = order(), first = now()
    func pick(_ target: Int, cancel: Bool = false) {
        let ids = order()   // Mac son kullanılana göre sırayı değiştirebilir, her seferinde yeniden oku
        let from = now(), n = ids.firstIndex(of: target)! - ids.firstIndex(of: from)!
        key(59, true, ctrl: true)
        for _ in 0..<abs(n) { key(n > 0 ? 124 : 123, true, ctrl: true); key(n > 0 ? 124 : 123, false, ctrl: true) }
        print("basılı"); wait(1.2); let held = now() == from
        if cancel { key(53, true, ctrl: true); key(53, false, ctrl: true) }
        let t = Date(); key(59, false, ctrl: false)
        while now() != target, Date().timeIntervalSince(t) < (cancel ? 1.5 : 5) { wait(0.05) }
        let took = Date().timeIntervalSince(t), ok = now() == (cancel ? from : target); wait(0.6)
        print(ids.firstIndex(of: from)! + 1, "->", ids.firstIndex(of: target)! + 1, cancel ? "Esc" : "", "| basılıyken yerinde:", held, "| sonuç:", ok ? "TAMAM" : "OLMADI", String(format: "%.1f sn", took))
    }
    let far = ids.first == first ? ids.last! : ids.first!
    pick(far, cancel: true)
    for t in [ids[0], ids[min(1, ids.count - 1)], ids[0], ids.last!, ids[0], first] where t != now() { pick(t) }
    exit(0)
}
if CommandLine.arguments.contains("--test-panel") {   // açık ayarlar panelinde ekler, gizler, siler; sonunda eski hâline döner
    setbuf(stdout, nil)
    guard AXIsProcessTrusted(), let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "local.barbar")
        .map(\.processIdentifier).first(where: { $0 != getpid() }) else { print("izin ya da çalışan Barbar yok"); exit(1) }
    func get(_ e: AXUIElement, _ k: String) -> Any? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, k as CFString, &v); return v }
    func all(_ e: AXUIElement) -> [AXUIElement] { [e] + (get(e, kAXChildrenAttribute) as? [AXUIElement] ?? []).flatMap(all) }
    func words(_ e: AXUIElement) -> [String] {
        let own = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXPlaceholderValueAttribute].compactMap { get(e, $0) as? String }
        let label = get(e, kAXTitleUIElementAttribute).map { get($0 as! AXUIElement, kAXValueAttribute) as? String } ?? nil
        return own + [label].compactMap { $0 }
    }
    let root = AXUIElementCreateApplication(pid)
    func find(_ text: String, _ role: String? = nil) -> AXUIElement? {
        (get(root, kAXWindowsAttribute) as? [AXUIElement] ?? []).flatMap(all).first {
            (role == nil || get($0, kAXRoleAttribute) as? String == role) && words($0).contains { $0.hasPrefix(text) } }
    }
    func press(_ t: String, _ role: String) { if let e = find(t, role) { AXUIElementPerformAction(e, kAXPressAction as CFString) } else { print("bulunamadı:", t) }; usleep(500_000) }
    func write(_ t: String) { if let e = find("youtube.com", "AXTextField") { AXUIElementSetAttributeValue(e, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        AXUIElementSetAttributeValue(e, kAXValueAttribute as CFString, t as CFString) } else { print("adres kutusu yok") }; usleep(400_000) }
    func saved() -> [Shortcut] { CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
        return (CFPreferencesCopyAppValue("shortcuts" as CFString, kCFPreferencesCurrentApplication) as? Data).flatMap { try? JSONDecoder().decode([Shortcut].self, from: $0) } ?? [] }
    func hidden() -> [String] { CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
        return CFPreferencesCopyAppValue("hidden" as CFString, kCFPreferencesCurrentApplication) as? [String] ?? [] }
    func check(_ t: String, _ ok: Bool) { print(ok ? "TAMAM " : "OLMADI", t) }
    print("dil:", t("Türkçe", "English")); let before = saved()
    press(t("Kısayol ekle", "Add shortcut"), "AXButton"); write("kelime"); press(t("Ekle", "Add"), "AXButton")
    check("yanlış adres uyarısı", find(t("Geçerli bir adres", "Enter a valid address")) != nil && saved() == before)
    write("youtube.com/feed"); press(t("Ekle", "Add"), "AXButton")
    check("site eklendi", saved().count == before.count + 1 && saved().last?.url.absoluteString == "https://youtube.com/feed")
    print("eklendi"); sleep(2)
    func color() -> String { CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
        return CFPreferencesCopyAppValue("accent" as CFString, kCFPreferencesCurrentApplication) as? String ?? RGB.standard.hex }
    let old = color()
    for p in RGB.presets { press(p.name, "AXButton"); check("renk: " + p.name, color() == p.rgb.hex) }
    if let p = RGB.presets.first(where: { $0.rgb.hex == old }) { press(p.name, "AXButton"); check("renk eski hâli", color() == old) }
    let was = hidden()
    press(Item.volume.title, "AXCheckBox"); check("ses gizlendi", hidden().contains("volume") != was.contains("volume"))
    press(Item.volume.title, "AXCheckBox"); check("ses geri geldi", Set(hidden()) == Set(was))
    press(t("youtube.com kısayolunu sil", "Delete youtube.com"), "AXButton"); check("silindi, eski hâli", saved() == before)
    exit(0)
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
