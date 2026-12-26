// Uygulama simgesini çizer: koyu zemin, çubuk ve mor işaret. Kullanım: icon <iconset klasörü>
import AppKit
func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let u = CGFloat(px) / 1024
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ c: NSColor) {
        c.setFill(); NSBezierPath(roundedRect: NSRect(x: x * u, y: y * u, width: w * u, height: h * u), xRadius: r * u, yRadius: r * u).fill()
    }
    let dim = NSColor(white: 0.62, alpha: 1)
    box(100, 100, 824, 824, 186, NSColor(red: 0.149, green: 0.129, blue: 0.361, alpha: 1))
    box(180, 400, 664, 224, 84, NSColor(white: 0.12, alpha: 1))
    box(220, 440, 192, 144, 52, NSColor(red: 0.686, green: 0.663, blue: 0.925, alpha: 1))
    for x in [484, 604, 724] as [CGFloat] { box(x, 476, 72, 72, 36, dim) }
    return rep.representation(using: .png, properties: [:])!
}
let dir = CommandLine.arguments[1]
for s in [16, 32, 128, 256, 512] {
    try! draw(s).write(to: URL(fileURLWithPath: "\(dir)/icon_\(s)x\(s).png"))
    try! draw(s * 2).write(to: URL(fileURLWithPath: "\(dir)/icon_\(s)x\(s)@2x.png"))
}
