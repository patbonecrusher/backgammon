// Draws the app icon.
// usage: swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit
import CoreGraphics
import ImageIO

let args = CommandLine.arguments
guard args.count > 1 else { print("usage: MakeIcon <out.png>"); exit(2) }

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [CGColor]) -> CGGradient { CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)! }

guard let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(2) }

// Felt, darker towards the corners. iOS rounds the corners itself, so the tile fills the image.
ctx.drawRadialGradient(gradient([rgb(0x2C8263), rgb(0x123D2D)]), startCenter: CGPoint(x: 512, y: 600), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 760, options: [.drawsAfterEndLocation])

// Four points rising from the bottom edge, alternating ivory and red.
let width: CGFloat = 256
for i in 0..<4 {
    let x = CGFloat(i) * width
    let path = CGMutablePath()
    path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x + width / 2, y: 800)); path.addLine(to: CGPoint(x: x + width, y: 0)); path.closeSubpath()
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let colors = i % 2 == 0 ? [rgb(0xF2E3BD), rgb(0xCDB98A)] : [rgb(0xB23A33), rgb(0x7A211D)]
    ctx.drawLinearGradient(gradient(colors), start: CGPoint(x: x, y: 800), end: CGPoint(x: x + width, y: 0), options: [])
    ctx.restoreGState()
}

/// A checker seen from above.
func checker(_ center: CGPoint, _ radius: CGFloat, _ colors: [CGColor]) {
    let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: rgb(0, 0.55))
    ctx.setFillColor(colors[1]); ctx.fillEllipse(in: rect)
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addEllipse(in: rect); ctx.clip()
    ctx.drawRadialGradient(gradient(colors), startCenter: CGPoint(x: center.x - radius * 0.3, y: center.y + radius * 0.35), startRadius: 0, endCenter: center, endRadius: radius * 1.25, options: [.drawsAfterEndLocation])
    ctx.restoreGState()
    ctx.setStrokeColor(rgb(0, 0.22)); ctx.setLineWidth(radius * 0.07)
    ctx.strokeEllipse(in: rect.insetBy(dx: radius * 0.3, dy: radius * 0.3))
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.25)); ctx.setLineWidth(radius * 0.03)
    ctx.strokeEllipse(in: rect.insetBy(dx: radius * 0.36, dy: radius * 0.36))
}

checker(CGPoint(x: 384, y: 250), 205, [rgb(0x55555C), rgb(0x101013)])
checker(CGPoint(x: 640, y: 520), 205, [rgb(0xFFFAEA), rgb(0xD3C097)])

guard let image = ctx.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, "public.png" as CFString, 1, nil) else { exit(2) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(2) }
