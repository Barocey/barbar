// Çubuğun görünümü. Renkleri ve boyutları değiştirmek için Style'a bak.
import SwiftUI

enum Style {
    static let pill = Color(red: 0.173, green: 0.173, blue: 0.173)
    static let text = Color(red: 0.933, green: 0.929, blue: 0.996)
    static let dim = Color(red: 0.75, green: 0.75, blue: 0.75)
    static var accent: Color { Settings.shared.accent.color }        // panelden seçilir
    static var onAccent: Color { Settings.shared.accent.ink.color }
    static let pillHeight: CGFloat = 24
    static let barHeight: CGFloat = 32
}

/// Sayı yerine renk: 0 sakin, 3 en yüksek. Sınırda gidip gelmesin diye inerken biraz pay bırakır.
struct Level: Equatable {
    let limits: [Double], slack: Double
    private(set) var value = 0
    init(_ limits: [Double], slack: Double) { self.limits = limits; self.slack = slack }
    mutating func update(_ x: Double) {
        while value < limits.count, x >= limits[value] { value += 1 }
        while value > 0, x < limits[value - 1] - slack { value -= 1 }
    }
}

struct Mark: Equatable { let display: String; let desk: Int }

final class Model: ObservableObject {
    var widths: [String: [Int: CGFloat]] = [:]   // ekran: [0 sol, 1 sağ] kutucukların toplam genişliği
    @Published var mark: Mark?   // Control ile gezdirilen ya da gidilmekte olan masaüstü
    @Published var heat = Level([60, 75, 90], slack: 3)      // derece
    @Published var cpu = Level([10, 50, 80], slack: 3)       // yüzde
    @Published var hasHeat = false
    private var cpuSmooth: Double?
    private let heatReader = Heat()
    @Published var desks: [String: DisplayDesks] = [:]
    @Published var appName = ""
    @Published var appIcon: NSImage?
    @Published var volume: Int?
    @Published var wifi = false
    @Published var battery: Battery.State?
    @Published var time = ""
    private let cpuReader = CPU()
    private let clock: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()

    func refreshDesks() {
        let d = Spaces.read()
        if let m = mark, going, Spaces.desks(d, m.display)?.current == m.desk { mark = nil; going = false }
        if d != desks { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { desks = d } }
    }
    func refreshApp() {
        guard let a = NSWorkspace.shared.frontmostApplication else { return }
        if a.localizedName != appName { appName = a.localizedName ?? ""; appIcon = a.icon }
    }
    /// Saniyede bir çağrılır. Ucuz ve hızlı değişenler sık, pahalı olanlar seyrek okunur;
    /// değişmeyen değer yazılmaz, çünkü her yazma bütün çubuğu yeniden çizdirir.
    func refreshStats() {
        defer { tick += 1 }
        let show = Settings.shared.shows
        set(\.time, clock.string(from: Date()))
        if show(.volume) { set(\.volume, Sound.read()) }
        if tick % 2 == 0, show(.cpu), let c = cpuReader.read().map(Double.init) {   // ani sıçramalar değil, son ~10 saniyenin gidişi
            cpuSmooth = (cpuSmooth ?? c) * 0.72 + c * 0.28
            var l = cpu; l.update(cpuSmooth!); set(\.cpu, l)
        }
        if tick % 10 == 0 {
            if show(.heat) { heatReader.read { t in
                self.set(\.hasHeat, t != nil)
                if let t { var l = self.heat; l.update(Double(t)); self.set(\.heat, l) }
            } }
            if show(.wifi) { set(\.wifi, Wifi.connected()) }
            if show(.battery) { set(\.battery, Battery.read()) }
        }
    }
    /// Gizli bir kutucuk açılınca değerini beklemeden okut.
    func readAllSoon() { tick = 0 }
    private var tick = 0
    private func set<T: Equatable>(_ k: ReferenceWritableKeyPath<Model, T>, _ v: T) { if self[keyPath: k] != v { self[keyPath: k] = v } }
    private var going = false
    func slide(to m: Mark) { going = false; withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) { mark = m } }
    func go(to desk: Int, display: String) {
        let m = Mark(display: display, desk: desk)
        slide(to: m); going = true
        Spaces.go(to: desk, display: display)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { if self.going, self.mark == m { self.going = false; self.mark = nil } }
    }
    func desks(for display: String) -> DisplayDesks { Spaces.desks(desks, display) ?? DisplayDesks() }
}

private struct PillColorKey: EnvironmentKey { static let defaultValue = Style.text }
extension EnvironmentValues { var pillColor: Color { get { self[PillColorKey.self] } set { self[PillColorKey.self] = newValue } } }

struct Pill<Content: View>: View {
    @Environment(\.pillColor) private var color
    var padding: CGFloat = 9
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 5) { content }
            .font(.system(size: 12, weight: .medium)).monospacedDigit()
            .foregroundStyle(color).lineLimit(1)
            .padding(.horizontal, padding).frame(height: Style.pillHeight)
            .background(Style.pill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
    }
}

struct BarView: View {
    @ObservedObject var settings = Settings.shared
    @ObservedObject var model: Model
    let display: String
    let sideWidth: CGFloat   // çentiğin bir yanında kalan yer
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) { desksPill; if settings.shows(.app) { appPill } }.background(measure(0)).frame(width: sideWidth, alignment: .leading)
            Spacer(minLength: 0)
            HStack(spacing: 6) { stats }.background(measure(1)).frame(width: sideWidth, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
        .contextMenu { Button(t("Ayarlar…", "Settings…")) { SettingsWindow.shared.show() }; Divider(); Button(t("Barbar'ı kapat", "Quit Barbar")) { NSApp.terminate(nil) } }
    }

    private func measure(_ side: Int) -> some View {
        GeometryReader { g in
            Color.clear.onAppear { model.widths[display, default: [:]][side] = g.size.width }
                .onChange(of: g.size.width) { _, w in model.widths[display, default: [:]][side] = w }
        }
    }

    private var desksPill: some View {
        let d = model.desks(for: display)
        return Pill(padding: 3) {
            HStack(spacing: 2) {
                ForEach(d.all, id: \.id) { desk in
                    let marked = model.mark.flatMap { $0.display == display ? $0.desk : nil } ?? d.current
                    let on = desk.id == marked
                    let number = (d.normal.firstIndex(of: desk) ?? 0) + 1
                    Button { model.go(to: desk.id, display: display) } label: {
                        Group {
                            if !desk.isFullscreen { Text("\(number)") }
                            else if let icon = NSRunningApplication(processIdentifier: desk.pid)?.icon {
                                Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                            } else { Image(systemName: "rectangle.fill") }
                        }
                            .foregroundStyle(on ? Style.onAccent : Style.dim)
                            .frame(width: 22, height: 18)
                            .background { if on {
                                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Style.accent)
                                    .matchedGeometryEffect(id: "secili", in: ns)
                            } }
                            .overlay { if !on, desk.id == d.current {   // seçerken nerede olduğun belli olsun
                                RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Style.accent.opacity(0.7), lineWidth: 1)
                            } }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel(desk.isFullscreen ? t("Tam ekran \(desk.name)", "Full screen \(desk.name)") : t("Masaüstü \(number)", "Desktop \(number)"))
                }
            }
        }
    }

    private var appPill: some View {
        Pill {
            if let icon = model.appIcon { Image(nsImage: icon).resizable().frame(width: 16, height: 16) }
            Text(model.appName).truncationMode(.tail)
        }
    }

    private static let heatColors: [Color] = [Style.text, .yellow, .orange, .red]
    private static let cpuColors: [Color] = [Style.text, .green, .orange, .red]

    @ViewBuilder private var stats: some View {
        ForEach(settings.shortcuts) { s in
            Button { NSWorkspace.shared.open(s.url) } label: { Pill { ShortcutIcon(shortcut: s) } }
                .buttonStyle(.plain).fixedSize().accessibilityLabel(s.name)
        }
        if model.hasHeat, settings.shows(.heat) {
            let h = model.heat.value
            link(["thermometer.low", "thermometer.medium", "thermometer.high", "thermometer.high"][h], nil, Item.heat.title) { open(app: "local.fanpaneli", or: "com.apple.ActivityMonitor") }
                .environment(\.pillColor, Self.heatColors[h])
        }
        if settings.shows(.cpu) {
            link("cpu", nil, Item.cpu.title) { open(app: "com.apple.ActivityMonitor") }
                .environment(\.pillColor, Self.cpuColors[model.cpu.value])
        }
        if let v = model.volume, settings.shows(.volume) {
            link(v == 0 ? "speaker.slash.fill" : v < 50 ? "speaker.wave.1.fill" : "speaker.wave.2.fill", percent(v), Item.volume.title) { system("com.apple.Sound-Settings.extension") }
        }
        if settings.shows(.wifi) { link(model.wifi ? "wifi" : "wifi.slash", nil, "Wi-Fi") { system("com.apple.wifi-settings-extension") } }
        if let b = model.battery, settings.shows(.battery) {
            link(b.plugged ? "battery.100percent.bolt" : "battery.\(min(100, (b.percent + 12) / 25 * 25))percent", percent(b.percent), Item.battery.title) { system("com.apple.Battery-Settings.extension") }
        }
        if settings.shows(.clock) { link(nil, model.time, Item.clock.title) { open(app: "com.apple.iCal") } }
    }

    private func link(_ icon: String?, _ text: String?, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Pill { if let icon { Image(systemName: icon) }; if let text { Text(text) } }
        }
        .buttonStyle(.plain).fixedSize().accessibilityLabel("\(name) \(text ?? "")")
    }
    private func percent(_ n: Int) -> String { t("%\(n)", "\(n)%") }
    private func system(_ id: String) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(id)")!) }
    private func open(app id: String, or other: String? = nil) {
        let ws = NSWorkspace.shared
        guard let u = ws.urlForApplication(withBundleIdentifier: id) ?? other.flatMap(ws.urlForApplication(withBundleIdentifier:)) else { return }
        NSWorkspace.shared.openApplication(at: u, configuration: .init())
    }
}
