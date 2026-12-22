// Renders the Recrown app icon (a gold "crown whorl" of dots on evergreen).
// Usage: swift scripts/make_app_icon.swift Recrown/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"
let side = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

guard let ctx = CGContext(
    data: nil,
    width: side,
    height: side,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fatalError("Could not create bitmap context")
}

// Evergreen background with a soft glow behind the mark.
let background = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(srgbRed: 0.118, green: 0.325, blue: 0.263, alpha: 1),
        CGColor(srgbRed: 0.043, green: 0.114, blue: 0.094, alpha: 1),
    ] as CFArray,
    locations: [0, 1]
)!
let center = CGPoint(x: 512, y: 512)
ctx.drawRadialGradient(
    background,
    startCenter: CGPoint(x: 512, y: 560),
    startRadius: 0,
    endCenter: center,
    endRadius: 780,
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Phyllotaxis spiral: the pattern of a hair whorl at the crown.
let dotCount = 96
let goldenAngle = 2.39996322972865
for index in 3..<dotCount {
    let fraction = (Double(index) + 0.5) / Double(dotCount)
    let radius = fraction.squareRoot() * 352
    let angle = Double(index) * goldenAngle
    let diameter = 20 + 46 * fraction
    let warmth = 0.82 + 0.18 * fraction
    ctx.setFillColor(CGColor(srgbRed: 0.957 * warmth + 0.03, green: 0.76 * warmth + 0.02, blue: 0.40 * warmth, alpha: 1))
    ctx.fillEllipse(in: CGRect(
        x: center.x + cos(angle) * radius - diameter / 2,
        y: center.y + sin(angle) * radius - diameter / 2,
        width: diameter,
        height: diameter
    ))
}

guard let image = ctx.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
          URL(fileURLWithPath: outputPath) as CFURL,
          UTType.png.identifier as CFString,
          1,
          nil
      )
else {
    fatalError("Could not create image destination")
}
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Could not write \(outputPath)")
}
print("Wrote \(outputPath)")
