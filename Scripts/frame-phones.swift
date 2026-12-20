import AppKit

let args = Array(CommandLine.arguments.dropFirst())
let checking = args.count == 2 && args[0] == "--check"
guard args.count == 4 || checking else {
    fputs("usage: frame-phones.swift ipad.png duo.png iphone.png ios.png (device hub window captures)\n", stderr)
    fputs("       frame-phones.swift --check capture.png (exits 1 until the capture shows a device)\n", stderr)
    exit(1)
}

func fail(_ message: String) -> Never {
    fputs(message + "\n", stderr)
    exit(1)
}

// flood fills the hub's backdrop away from the middle column's edges, leaving the device
func cutOut(_ path: String) -> CGImage {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
          let source = NSBitmapImageRep(data: data)?.cgImage else { fail("Could not read \(path)") }
    let width = source.width, height = source.height
    let area = (x: Int(Double(width) * 0.2), y: Int(Double(height) * 0.075),
                right: Int(Double(width) * 0.78), bottom: Int(Double(height) * 0.925))
    let columns = area.right - area.x, rows = area.bottom - area.y
    var pixels = [UInt8](repeating: 0, count: columns * rows * 4)
    guard let context = CGContext(data: &pixels, width: columns, height: rows, bitsPerComponent: 8,
                                  bytesPerRow: columns * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fail("Could not read \(path)") }
    context.draw(source, in: CGRect(x: -area.x, y: -(height - area.bottom), width: width, height: height))

    let corner = 0
    let backdrop = (Int(pixels[corner]), Int(pixels[corner + 1]), Int(pixels[corner + 2]))
    func isBackdrop(_ index: Int) -> Bool {
        let offset = index * 4
        return abs(Int(pixels[offset]) - backdrop.0) + abs(Int(pixels[offset + 1]) - backdrop.1)
            + abs(Int(pixels[offset + 2]) - backdrop.2) < 24
    }
    var cleared = [Bool](repeating: false, count: columns * rows)
    var stack: [Int] = []
    for x in 0..<columns { stack += [x, (rows - 1) * columns + x] }
    for y in 0..<rows { stack += [y * columns, y * columns + columns - 1] }
    while let index = stack.popLast() {
        guard !cleared[index], isBackdrop(index) else { continue }
        cleared[index] = true
        let x = index % columns, y = index / columns
        if x > 0 { stack.append(index - 1) }
        if x < columns - 1 { stack.append(index + 1) }
        if y > 0 { stack.append(index - columns) }
        if y < rows - 1 { stack.append(index + columns) }
    }

    var bounds = (minX: columns, minY: rows, maxX: -1, maxY: -1)
    for index in 0..<cleared.count {
        if cleared[index] {
            pixels.replaceSubrange(index * 4..<index * 4 + 4, with: [0, 0, 0, 0])
        } else {
            let x = index % columns, y = index / columns
            bounds = (min(bounds.minX, x), min(bounds.minY, y), max(bounds.maxX, x), max(bounds.maxY, y))
        }
    }
    guard bounds.maxX > bounds.minX, let image = context.makeImage(),
          let device = image.cropping(to: CGRect(x: bounds.minX, y: bounds.minY,
                                                 width: bounds.maxX - bounds.minX + 1, height: bounds.maxY - bounds.minY + 1))
    else { fail("No device found in \(path)") }
    return device
}

if checking {
    _ = cutOut(args[1])
    exit(0)
}

let devices = args.dropLast().map(cutOut)
let canvas = CGSize(width: 2400, height: 1520)

enum Fit { case height(CGFloat), width(CGFloat) }
let layout: [(origin: CGPoint, fit: Fit)] = [
    (CGPoint(x: 686, y: 60), .height(1340)),
    (CGPoint(x: 130, y: 686), .width(936)),
    (CGPoint(x: 1696, y: 190), .height(1230)),
]

guard let context = CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8,
                              bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fail("Could not draw the composite") }
context.interpolationQuality = .high
let card = CGPath(roundedRect: CGRect(origin: .zero, size: canvas), cornerWidth: 48, cornerHeight: 48, transform: nil)
context.addPath(card)
context.clip()
context.setFillColor(CGColor(srgbRed: 14 / 255, green: 14 / 255, blue: 16 / 255, alpha: 1))
context.fill(CGRect(origin: .zero, size: canvas))

for (device, place) in zip(devices, layout) {
    let aspect = CGFloat(device.width) / CGFloat(device.height)
    let size: CGSize
    switch place.fit {
    case .height(let height): size = CGSize(width: height * aspect, height: height)
    case .width(let width): size = CGSize(width: width, height: width / aspect)
    }
    let rect = CGRect(x: place.origin.x, y: canvas.height - place.origin.y - size.height, width: size.width, height: size.height)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -36), blur: 56, color: CGColor(gray: 0, alpha: 0.7))
    context.draw(device, in: rect)
    context.restoreGState()
}

guard let composite = context.makeImage(),
      let png = NSBitmapImageRep(cgImage: composite).representation(using: .png, properties: [:]) else {
    fail("Could not encode the composite")
}
do {
    try png.write(to: URL(fileURLWithPath: args[3]))
} catch {
    fail("Could not write \(args[3]): \(error)")
}
