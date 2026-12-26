// Control + ok: Barbar'daki işareti gezdirir. Control bırakılınca o masaüstüne gidilir, Esc vazgeçirir.
import AppKit

final class KeyPicker {
    private let model: Model
    private let changed: () -> Void
    private var tap: CFMachPort?
    private var picking = false

    init(model: Model, changed: @escaping () -> Void) { self.model = model; self.changed = changed }

    /// Erişilebilirlik izni yoksa bir şey yapmaz; izin gelince tekrar çağrılması yeter.
    func start() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let mask = [CGEventType.keyDown, .keyUp, .flagsChanged].reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, me in
                let k = Unmanaged<KeyPicker>.fromOpaque(me!).takeUnretainedValue()
                return k.handle(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    /// true: tuşu Barbar kullandı, Mac'e iletilmesin.
    private func handle(_ type: CGEventType, _ e: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            picking = false; model.mark = nil
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if e.getIntegerValueField(.eventSourceUserData) == Spaces.ownEvent { return false }
        let key = e.getIntegerValueField(.keyboardEventKeycode)
        if type == .flagsChanged {
            if picking, !e.flags.contains(.maskControl) { finish() }
            return false
        }
        if picking, key == 53 {
            if type == .keyDown { picking = false; model.mark = nil; changed() }
            return true
        }
        guard key == 123 || key == 124 else { return false }
        if type == .keyUp { return picking }
        guard e.flags.contains(.maskControl), e.flags.isDisjoint(with: [.maskCommand, .maskAlternate, .maskShift]) else { return false }
        return move(key == 124 ? 1 : -1)
    }

    private func move(_ by: Int) -> Bool {
        if !picking {
            let mouse = NSEvent.mouseLocation
            guard let id = (NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)?.uuid else { return false }
            model.refreshDesks()
            let d = model.desks(for: id)
            guard d.all.count > 1, d.all.contains(where: { $0.id == d.current }) else { return false }
            picking = true
            model.mark = Mark(display: id, desk: d.current)
        }
        guard let m = model.mark else { picking = false; return false }
        let all = model.desks(for: m.display).all
        let i = all.firstIndex { $0.id == m.desk } ?? 0
        model.slide(to: Mark(display: m.display, desk: all[min(max(i + by, 0), all.count - 1)].id))
        changed()
        return true
    }

    private func finish() {
        picking = false
        guard let m = model.mark else { return }
        if model.desks(for: m.display).current == m.desk { model.mark = nil; changed(); return }
        DispatchQueue.main.async { self.model.go(to: m.desk, display: m.display) }
    }
}
