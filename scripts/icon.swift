import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Draw the keypad directly at each output resolution. No source bitmap is needed.
func render(_ edge: Int, to url: URL) {
    let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
    let canvas = CGContext(data: nil, width: edge, height: edge, bitsPerComponent: 8, bytesPerRow: 0,
                           space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(edge) / 1024
    canvas.scaleBy(x: scale, y: scale)
    let base = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 186, cornerHeight: 186, transform: nil)
    canvas.saveGState()
    canvas.setShadow(offset: CGSize(width: 0, height: -15 * scale), blur: 24 * scale,
                     color: CGColor(gray: 0, alpha: 0.32))
    canvas.addPath(base)
    canvas.fillPath()
    canvas.restoreGState()

    canvas.addPath(base)
    canvas.clip()
    let colors = [
        CGColor(red: 0.49, green: 0.32, blue: 1, alpha: 1),
        CGColor(red: 0.22, green: 0.29, blue: 0.88, alpha: 1),
        CGColor(red: 0.02, green: 0.67, blue: 0.78, alpha: 1)
    ]
    let gradient = CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: [0, 0.5, 1])!
    canvas.drawLinearGradient(gradient, start: CGPoint(x: 230, y: 910), end: CGPoint(x: 790, y: 100),
                              options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    canvas.setStrokeColor(CGColor(gray: 1, alpha: 0.24))
    canvas.setLineWidth(10)
    canvas.addPath(base)
    canvas.strokePath()

    canvas.setFillColor(CGColor(gray: 1, alpha: 0.98))
    for row in -1...1 {
        for column in -1...1 {
            let x = CGFloat(512 + 195 * column)
            let y = CGFloat(512 + 195 * row)
            canvas.fillEllipse(in: CGRect(x: x - 58, y: y - 58, width: 116, height: 116))
        }
    }

    let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(output, canvas.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(output))
}

let folder = URL(fileURLWithPath: ".build/Passmin.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    render(size, to: folder.appendingPathComponent("icon_\(size)x\(size).png"))
    render(size * 2, to: folder.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
