// Ayarlar: hangi kutucuklar görünsün, kişisel kısayollar, açılışta başlama.
import SwiftUI
import ServiceManagement

/// Türkçe ve İngilizce metin yan yana; seçili dile göre biri döner.
func t(_ tr: String, _ en: String) -> String { Settings.shared.turkish ? tr : en }

/// Kaydedilebilen renk; "AFA9EC" gibi yazılır.
struct RGB: Equatable {
    var r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    init?(hex: String) {
        guard hex.count == 6, let n = UInt32(hex, radix: 16) else { return nil }
        self.init(Double(n >> 16 & 255) / 255, Double(n >> 8 & 255) / 255, Double(n & 255) / 255)
    }
    init?(_ c: Color) {
        guard let n = NSColor(c).usingColorSpace(.sRGB) else { return nil }
        func clamp(_ x: CGFloat) -> Double { min(max(Double(x), 0), 1) }
        self.init(clamp(n.redComponent), clamp(n.greenComponent), clamp(n.blueComponent))
    }
    var hex: String { String(format: "%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded())) }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }

    private var luminance: Double {
        func lin(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
    func contrast(_ o: RGB) -> Double { (max(luminance, o.luminance) + 0.05) / (min(luminance, o.luminance) + 0.05) }
    /// Bu rengin üstünde okunan yazı rengi: önce aynı rengin koyusu, olmazsa siyah ya da beyaz.
    var ink: RGB { [RGB(r * 0.25, g * 0.25, b * 0.35), RGB(0, 0, 0), RGB(1, 1, 1)].first { contrast($0) >= 4.5 } ?? RGB(1, 1, 1) }

    static let standard = RGB(hex: "AFA9EC")!
    static var presets: [(name: String, rgb: RGB)] {
        [(t("Mor", "Purple"), "AFA9EC"), (t("Mavi", "Blue"), "85B7EB"), (t("Turkuaz", "Teal"), "5DCAA5"), (t("Yeşil", "Green"), "97C459"),
         (t("Sarı", "Yellow"), "FAC775"), (t("Turuncu", "Orange"), "F0997B"), (t("Pembe", "Pink"), "ED93B1"), (t("Gri", "Gray"), "D1D1D1")]
            .map { ($0.0, RGB(hex: $0.1)!) }
    }
}

enum Language: String, CaseIterable { case auto, tr, en }

enum Item: String, CaseIterable, Identifiable {
    case app, heat, cpu, volume, wifi, battery, clock
    var id: String { rawValue }
    var title: String {
        switch self {
        case .app: t("Açık uygulama", "Active app"); case .heat: t("Sıcaklık", "Temperature")
        case .cpu: t("İşlemci", "CPU"); case .volume: t("Ses", "Volume")
        case .wifi: "Wi-Fi"; case .battery: t("Pil", "Battery"); case .clock: t("Saat", "Clock")
        }
    }
    var icon: String {
        switch self {
        case .app: "macwindow"; case .heat: "thermometer.medium"; case .cpu: "cpu"; case .volume: "speaker.wave.2.fill"
        case .wifi: "wifi"; case .battery: "battery.100percent"; case .clock: "clock"
        }
    }
}

struct Shortcut: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String, icon: String, url: URL
    var isApp: Bool { url.isFileURL }

    /// "youtube.com" gibi yazılanı tamamlar; yalnızca web adreslerini kabul eder.
    static func webURL(_ text: String) -> URL? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(" ") else { return nil }
        guard let u = URL(string: t.contains("://") ? t : "https://" + t), ["http", "https"].contains(u.scheme?.lowercased()),
              let host = u.host(), host == "localhost" || (host.contains(".") && !host.hasPrefix(".") && !host.hasSuffix(".")) else { return nil }
        return u
    }
    static let icons = ["globe", "book.fill", "graduationcap.fill", "stethoscope", "cross.case.fill", "brain.head.profile",
        "pencil", "doc.text.fill", "folder.fill", "calendar", "envelope.fill", "message.fill",
        "play.rectangle.fill", "music.note", "gamecontroller.fill", "newspaper.fill", "cart.fill", "creditcard.fill",
        "map.fill", "camera.fill", "photo.fill", "star.fill", "heart.fill", "terminal.fill"]
    static let limit = 6   // çentiğin yanına sığsın
}

final class Settings: ObservableObject {
    static let shared = Settings()
    private let store = UserDefaults.standard
    @Published var hidden: Set<String> { didSet { store.set(Array(hidden), forKey: "hidden") } }
    @Published var shortcuts: [Shortcut] { didSet { store.set(try? JSONEncoder().encode(shortcuts), forKey: "shortcuts") } }

    @Published var accent: RGB { didSet { store.set(accent.hex, forKey: "accent") } }
    @Published var language: Language { didSet { store.set(language.rawValue, forKey: "language") } }
    /// Otomatikte Mac'in dili Türkçeyse Türkçe, değilse İngilizce.
    var turkish: Bool { language == .auto ? Locale.preferredLanguages.first?.hasPrefix("tr") ?? false : language == .tr }

    private init() {
        accent = store.string(forKey: "accent").flatMap { RGB(hex: $0) } ?? .standard
        language = store.string(forKey: "language").flatMap(Language.init) ?? .auto
        hidden = Set(store.stringArray(forKey: "hidden") ?? [])
        shortcuts = store.data(forKey: "shortcuts").flatMap { try? JSONDecoder().decode([Shortcut].self, from: $0) } ?? []
    }
    func shows(_ i: Item) -> Bool { !hidden.contains(i.rawValue) }
    func toggle(_ i: Item) -> Binding<Bool> {
        Binding { self.shows(i) } set: { on in if on { self.hidden.remove(i.rawValue) } else { self.hidden.insert(i.rawValue) } }
    }
}

struct ShortcutIcon: View {
    let shortcut: Shortcut
    var body: some View {
        if shortcut.isApp { Image(nsImage: NSWorkspace.shared.icon(forFile: shortcut.url.path)).resizable().frame(width: 16, height: 16) }
        else { Image(systemName: shortcut.icon) }
    }
}

struct SettingsView: View {
    @ObservedObject var settings = Settings.shared
    @State private var adding = false
    @State private var atLogin = SMAppService.mainApp.status == .enabled
    @State private var trusted = AXIsProcessTrusted()

    var body: some View {
        Form {
            Section(t("Kısayollarım", "My shortcuts")) {
                ForEach(settings.shortcuts) { s in
                    HStack(spacing: 10) {
                        ShortcutIcon(shortcut: s).frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.name)
                            Text(s.isApp ? t("Uygulama", "App") : s.url.host() ?? "").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { move(s, -1) } label: { Image(systemName: "chevron.up") }
                            .disabled(s == settings.shortcuts.first).accessibilityLabel(t("\(s.name) kısayolunu öne al", "Move \(s.name) earlier"))
                        Button { move(s, 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(s == settings.shortcuts.last).accessibilityLabel(t("\(s.name) kısayolunu geriye al", "Move \(s.name) later"))
                        Button { settings.shortcuts.removeAll { $0.id == s.id } } label: { Image(systemName: "trash") }
                            .accessibilityLabel(t("\(s.name) kısayolunu sil", "Delete \(s.name)"))
                    }
                    .buttonStyle(.borderless)
                }
                if adding {
                    AddShortcut { new in
                        if let new { settings.shortcuts.append(new) }
                        adding = false
                    }
                } else if settings.shortcuts.count < Shortcut.limit {
                    Button { adding = true } label: { Label(t("Kısayol ekle", "Add shortcut"), systemImage: "plus") }
                } else {
                    Text(t("En fazla \(Shortcut.limit) kısayol sığıyor. Yenisi için birini sil.", "Up to \(Shortcut.limit) shortcuts fit. Delete one to add another.")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(t("Çubukta görünsün", "Show in bar")) {
                ForEach(Item.allCases) { i in
                    Toggle(isOn: settings.toggle(i)) { HStack(spacing: 10) { Image(systemName: i.icon).frame(width: 22); Text(i.title) } }
                        .accessibilityLabel(i.title)
                }
            }
            Section(t("Renk", "Color")) {
                HStack(spacing: 10) {
                    ForEach(RGB.presets, id: \.rgb.hex) { p in
                        Button { settings.accent = p.rgb } label: {
                            Circle().fill(p.rgb.color).frame(width: 24, height: 24)
                                .overlay { if settings.accent == p.rgb {
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(p.rgb.ink.color)
                                } }
                        }
                        .buttonStyle(.plain).accessibilityLabel(p.name)
                        .accessibilityAddTraits(settings.accent == p.rgb ? .isSelected : [])
                    }
                }
                ColorPicker(t("Kendi rengim", "Custom color"), selection: Binding { settings.accent.color } set: { c in
                    if let c = RGB(c) { settings.accent = c }
                }, supportsOpacity: false)
            }
            Section(t("Genel", "General")) {
                Picker(t("Dil", "Language"), selection: $settings.language) {
                    Text(t("Otomatik", "Automatic")).tag(Language.auto); Text("Türkçe").tag(Language.tr); Text("English").tag(Language.en)
                }
                Toggle(t("Mac açılınca başlat", "Start at login"), isOn: Binding { atLogin } set: { on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    atLogin = SMAppService.mainApp.status == .enabled
                })
                LabeledContent(t("Erişilebilirlik izni", "Accessibility permission")) {
                    if trusted { Text(t("Verildi", "Allowed")).foregroundStyle(.secondary) }
                    else { Button(t("Ayarı aç", "Open setting")) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) } }
                }
                Button(t("Barbar'ı kapat", "Quit Barbar")) { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 720)
        .onChange(of: settings.language, initial: true) { SettingsWindow.shared.retitle() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            trusted = AXIsProcessTrusted(); atLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func move(_ s: Shortcut, _ by: Int) {
        guard let i = settings.shortcuts.firstIndex(of: s), settings.shortcuts.indices.contains(i + by) else { return }
        settings.shortcuts.swapAt(i, i + by)
    }
}

private struct AddShortcut: View {
    let done: (Shortcut?) -> Void
    @State private var isApp = false
    @State private var name = ""
    @State private var address = ""
    @State private var icon = "globe"
    @State private var app: URL?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(t("Tür", "Type"), selection: $isApp) { Text(t("Web sitesi", "Website")).tag(false); Text(t("Uygulama", "App")).tag(true) }
                .pickerStyle(.segmented).labelsHidden()
            if isApp {
                HStack {
                    if let app {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable().frame(width: 20, height: 20)
                        Text(app.deletingPathExtension().lastPathComponent)
                    } else { Text(t("Uygulama seçilmedi", "No app chosen")).foregroundStyle(.secondary) }
                    Spacer()
                    Button(t("Seç…", "Choose…"), action: choose)
                }
            } else {
                TextField(t("Adres", "Address"), text: $address, prompt: Text("youtube.com")).onSubmit(save)
                TextField(t("Ad", "Name"), text: $name, prompt: Text(t("İstersen boş bırak", "Optional"))).onSubmit(save)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 4), count: 12), spacing: 4) {
                    ForEach(Shortcut.icons, id: \.self) { i in
                        Button { icon = i } label: {
                            Image(systemName: i).frame(width: 28, height: 26)
                                .foregroundStyle(icon == i ? Style.onAccent : .primary)
                                .background(icon == i ? Style.accent : .clear, in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel(t("Simge", "Icon") + " \(i)")
                    }
                }
            }
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button(t("Vazgeç", "Cancel")) { done(nil) }
                Button(t("Ekle", "Add"), action: save).buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 4)
        .onChange(of: address) { problem = nil }.onChange(of: isApp) { problem = nil }
    }

    private func choose() {
        let p = NSOpenPanel()
        p.directoryURL = URL(fileURLWithPath: "/Applications"); p.allowedContentTypes = [.application]
        p.prompt = t("Seç", "Choose")
        if p.runModal() == .OK { app = p.url; problem = nil }
    }
    private func save() {
        if isApp {
            guard let app else { problem = t("Önce bir uygulama seç.", "Choose an app first."); return }
            done(Shortcut(name: app.deletingPathExtension().lastPathComponent, icon: "app", url: app))
        } else {
            guard let u = Shortcut.webURL(address) else { problem = t("Geçerli bir adres yaz, örneğin youtube.com", "Enter a valid address, such as youtube.com"); return }
            let n = name.trimmingCharacters(in: .whitespaces)
            done(Shortcut(name: n.isEmpty ? u.host() ?? "Site" : n, icon: icon, url: u))
        }
    }
}

final class SettingsWindow {
    static let shared = SettingsWindow()
    private var window: NSWindow?

    func show() {
        let w = window ?? {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]   // tam ekran uygulamanın üstünde de açılsın
            w.center(); window = w
            return w
        }()
        retitle()
        NSColorPanel.shared.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    func retitle() { window?.title = t("Barbar Ayarları", "Barbar Settings"); Self.installMenu() }

    /// Menüsü görünmese de yapıştır, kopyala gibi kısayollar bu menü olmadan çalışmaz.
    static func installMenu() {
        let main = NSMenu(), edit = NSMenu(title: t("Düzen", "Edit")), item = NSMenuItem()
        for (title, s, k) in [(t("Kes", "Cut"), #selector(NSText.cut(_:)), "x"), (t("Kopyala", "Copy"), #selector(NSText.copy(_:)), "c"),
                          (t("Yapıştır", "Paste"), #selector(NSText.paste(_:)), "v"), (t("Tümünü Seç", "Select All"), #selector(NSText.selectAll(_:)), "a"),
                          (t("Pencereyi Kapat", "Close Window"), #selector(NSWindow.performClose(_:)), "w")] {
            edit.addItem(withTitle: title, action: s, keyEquivalent: k)
        }
        item.submenu = edit; main.addItem(NSMenuItem()); main.addItem(item)
        NSApp.mainMenu = main
    }
}
