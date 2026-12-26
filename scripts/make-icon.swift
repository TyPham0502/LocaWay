// Vẽ biểu tượng app: swift scripts/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon.png
// Logo hiện trong app dùng cùng hình, thu nhỏ bằng: sips -Z 192 <icon.png> --out App/Assets.xcassets/Logo.imageset/logo.png
import AppKit

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
// App Store không nhận biểu tượng có kênh trong suốt.
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

let gradient = CGGradient(colorsSpace: space, colors: [color(0x7B68F6), color(0x3F2BC0)] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

// Chiếc ghim nghiêng 45 độ như đang bay đi; mũi ghim là gốc tọa độ.
context.translateBy(x: 418, y: 372)
context.rotate(by: -.pi / 4)
let center = CGPoint(x: 0, y: 330), radius: CGFloat = 196
let half = acos(radius / center.y)
let pin = CGMutablePath()
pin.move(to: .zero)
pin.addArc(center: center, radius: radius, startAngle: -.pi / 2 + half, endAngle: -.pi / 2 - half, clockwise: false)
pin.closeSubpath()
context.setFillColor(color(0xFFFFFF))
context.setStrokeColor(color(0xFFFFFF))
context.setLineJoin(.round)
context.setLineWidth(28)
context.addPath(pin)
context.drawPath(using: .fillStroke)
context.setFillColor(color(0x4A35CF))
context.fillEllipse(in: CGRect(x: center.x - 80, y: center.y - 80, width: 160, height: 160))

// Ba vệt phía sau mũi ghim.
context.setLineCap(.round)
context.setLineWidth(46)
for (x, top, alpha) in [(0, -78, 0.95), (-104, 10, 0.6), (104, 10, 0.6)] as [(CGFloat, CGFloat, CGFloat)] {
    context.setStrokeColor(color(0xFFFFFF, alpha))
    context.move(to: CGPoint(x: x, y: top))
    context.addLine(to: CGPoint(x: x, y: top - 150))
    context.strokePath()
}

let image = NSBitmapImageRep(cgImage: context.makeImage()!)
try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
