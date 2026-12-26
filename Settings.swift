// Ayarlar: hangi kutucuklar görünsün, kişisel kısayollar, açılışta başlama.
import SwiftUI
import ServiceManagement

enum Item: String, CaseIterable, Identifiable {
    case app, heat, cpu, volume, wifi, battery, clock
    var id: String { rawValue }
    var title: String {
        switch self {
        case .app: "Açık uygulama"; case .heat: "Sıcaklık"; case .cpu: "İşlemci"; case .volume: "Ses"
        case .wifi: "Wi-Fi"; case .battery: "Pil"; case .clock: "Saat"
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

    private init() {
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
            Section("Kısayollarım") {
                ForEach(settings.shortcuts) { s in
                    HStack(spacing: 10) {
                        ShortcutIcon(shortcut: s).frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.name)
                            Text(s.isApp ? "Uygulama" : s.url.host() ?? "").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { move(s, -1) } label: { Image(systemName: "chevron.up") }
                            .disabled(s == settings.shortcuts.first).accessibilityLabel("\(s.name) kısayolunu öne al")
                        Button { move(s, 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(s == settings.shortcuts.last).accessibilityLabel("\(s.name) kısayolunu geriye al")
                        Button { settings.shortcuts.removeAll { $0.id == s.id } } label: { Image(systemName: "trash") }
                            .accessibilityLabel("\(s.name) kısayolunu sil")
                    }
                    .buttonStyle(.borderless)
                }
                if adding {
                    AddShortcut { new in
                        if let new { settings.shortcuts.append(new) }
                        adding = false
                    }
                } else if settings.shortcuts.count < Shortcut.limit {
                    Button { adding = true } label: { Label("Kısayol ekle", systemImage: "plus") }
                } else {
                    Text("En fazla \(Shortcut.limit) kısayol sığıyor. Yenisi için birini sil.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Çubukta görünsün") {
                ForEach(Item.allCases) { i in
                    Toggle(isOn: settings.toggle(i)) { HStack(spacing: 10) { Image(systemName: i.icon).frame(width: 22); Text(i.title) } }
                        .accessibilityLabel(i.title)
                }
            }
            Section("Genel") {
                Toggle("Mac açılınca başlat", isOn: Binding { atLogin } set: { on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    atLogin = SMAppService.mainApp.status == .enabled
                })
                LabeledContent("Erişilebilirlik izni") {
                    if trusted { Text("Verildi").foregroundStyle(.secondary) }
                    else { Button("Ayarı aç") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) } }
                }
                Button("Barbar'ı kapat") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 620)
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
            Picker("Tür", selection: $isApp) { Text("Web sitesi").tag(false); Text("Uygulama").tag(true) }
                .pickerStyle(.segmented).labelsHidden()
            if isApp {
                HStack {
                    if let app {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable().frame(width: 20, height: 20)
                        Text(app.deletingPathExtension().lastPathComponent)
                    } else { Text("Uygulama seçilmedi").foregroundStyle(.secondary) }
                    Spacer()
                    Button("Seç…", action: choose)
                }
            } else {
                TextField("Adres", text: $address, prompt: Text("youtube.com")).onSubmit(save)
                TextField("Ad", text: $name, prompt: Text("İstersen boş bırak")).onSubmit(save)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 4), count: 12), spacing: 4) {
                    ForEach(Shortcut.icons, id: \.self) { i in
                        Button { icon = i } label: {
                            Image(systemName: i).frame(width: 28, height: 26)
                                .foregroundStyle(icon == i ? Style.onAccent : .primary)
                                .background(icon == i ? Style.accent : .clear, in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel("Simge \(i)")
                    }
                }
            }
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Vazgeç") { done(nil) }
                Button("Ekle", action: save).buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 4)
        .onChange(of: address) { problem = nil }.onChange(of: isApp) { problem = nil }
    }

    private func choose() {
        let p = NSOpenPanel()
        p.directoryURL = URL(fileURLWithPath: "/Applications"); p.allowedContentTypes = [.application]
        p.prompt = "Seç"
        if p.runModal() == .OK { app = p.url; problem = nil }
    }
    private func save() {
        if isApp {
            guard let app else { problem = "Önce bir uygulama seç."; return }
            done(Shortcut(name: app.deletingPathExtension().lastPathComponent, icon: "app", url: app))
        } else {
            guard let u = Shortcut.webURL(address) else { problem = "Geçerli bir adres yaz, örneğin youtube.com"; return }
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
            w.title = "Barbar Ayarları"; w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]   // tam ekran uygulamanın üstünde de açılsın
            w.center(); window = w
            return w
        }()
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    /// Menüsü görünmese de yapıştır, kopyala gibi kısayollar bu menü olmadan çalışmaz.
    static func installMenu() {
        let main = NSMenu(), edit = NSMenu(title: "Düzen"), item = NSMenuItem()
        for (t, s, k) in [("Kes", #selector(NSText.cut(_:)), "x"), ("Kopyala", #selector(NSText.copy(_:)), "c"),
                          ("Yapıştır", #selector(NSText.paste(_:)), "v"), ("Tümünü Seç", #selector(NSText.selectAll(_:)), "a"),
                          ("Pencereyi Kapat", #selector(NSWindow.performClose(_:)), "w")] {
            edit.addItem(withTitle: t, action: s, keyEquivalent: k)
        }
        item.submenu = edit; main.addItem(NSMenuItem()); main.addItem(item)
        NSApp.mainMenu = main
    }
}
