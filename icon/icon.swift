// Bakbak app icon: a speech bubble caught mid-chatter.
// Usage: swift icon.swift out.png 1024
import CoreGraphics
import Foundation
import ImageIO

let args = CommandLine.arguments
guard args.count == 3, let size = Int(args[2]), (16...1024).contains(size) else {
    print("usage: swift icon.swift out.png <16...1024>")
    exit(1)
}

func color(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}
let tomato = color(0xF4472B), cream = color(0xFFF1D6), plum = color(0x4A0D26)

/// Rounded rectangle with continuous corners: each corner is a cubic superellipse
/// that passes through the same diagonal point as a circle of the given radius.
func continuousRect(_ r: CGRect, radius: CGFloat) -> CGPath {
    let reach = radius * 1.42, steps = 64
    let path = CGMutablePath()
    for corner in 0..<4 {
        for step in 0...steps {
            let angle = (CGFloat(corner) + CGFloat(step) / CGFloat(steps)) * .pi / 2
            let (c, s) = (cos(angle), sin(angle))
            let right = corner == 0 || corner == 3, bottom = corner < 2
            let x = (right ? r.maxX - reach : r.minX + reach) + copysign(pow(abs(c), 2 / 3), c) * reach
            let y = (bottom ? r.maxY - reach : r.minY + reach) + copysign(pow(abs(s), 2 / 3), s) * reach
            let point = CGPoint(x: x, y: y)
            if path.isEmpty { path.move(to: point) } else { path.addLine(to: point) }
        }
    }
    path.closeSubpath()
    return path
}

let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// Draw everything in a 1024 canvas with y pointing down.
let scale = CGFloat(size) / 1024
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: scale, y: -scale)

func fill(_ path: CGPath, _ c: CGColor) {
    ctx.addPath(path)
    ctx.setFillColor(c)
    ctx.fillPath()
}

// Tile. Shadow values are in device pixels, so they are scaled by hand.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 24 * scale,
              color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28))
fill(continuousRect(CGRect(x: 100, y: 100, width: 824, height: 824), radius: 185), tomato)
ctx.restoreGState()

// Speech bubble with a thick, rounded tail that flows out of the lower left corner.
// Straight edges sit on multiples of 32 so they stay crisp at small sizes.
let tail = CGMutablePath()
tail.move(to: CGPoint(x: 230, y: 570))
tail.addCurve(to: CGPoint(x: 272, y: 706), control1: CGPoint(x: 238, y: 640), control2: CGPoint(x: 272, y: 660))
tail.addCurve(to: CGPoint(x: 250, y: 776), control1: CGPoint(x: 272, y: 738), control2: CGPoint(x: 258, y: 758))
tail.addCurve(to: CGPoint(x: 284, y: 806), control1: CGPoint(x: 240, y: 798), control2: CGPoint(x: 258, y: 812))
tail.addCurve(to: CGPoint(x: 540, y: 704), control1: CGPoint(x: 370, y: 790), control2: CGPoint(x: 430, y: 704))
tail.addLine(to: CGPoint(x: 540, y: 570))
tail.closeSubpath()
fill(tail, cream)
fill(continuousRect(CGRect(x: 224, y: 224, width: 576, height: 480), radius: 150), cream)

// Mouth, wide open.
let mouth = CGMutablePath()
mouth.move(to: CGPoint(x: 364, y: 320))
mouth.addLine(to: CGPoint(x: 660, y: 320))
mouth.addQuadCurve(to: CGPoint(x: 704, y: 364), control: CGPoint(x: 704, y: 320))
mouth.addCurve(to: CGPoint(x: 512, y: 592), control1: CGPoint(x: 704, y: 500), control2: CGPoint(x: 622, y: 592))
mouth.addCurve(to: CGPoint(x: 320, y: 364), control1: CGPoint(x: 402, y: 592), control2: CGPoint(x: 320, y: 500))
mouth.addQuadCurve(to: CGPoint(x: 364, y: 320), control: CGPoint(x: 320, y: 320))
fill(mouth, plum)

// Tongue, kept inside the mouth.
ctx.addPath(mouth)
ctx.clip()
fill(CGPath(ellipseIn: CGRect(x: 384, y: 464, width: 256, height: 220), transform: nil), tomato)

let url = URL(fileURLWithPath: args[1]) as CFURL
guard let image = ctx.makeImage(),
      let out = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(out, image, nil)
exit(CGImageDestinationFinalize(out) ? 0 : 1)
