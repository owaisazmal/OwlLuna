import Accelerate
import CoreGraphics

/// In 8-bit bitmaps Core Graphics has room for about seven see-through colours at a time, shared by every thread. With more
/// in use it finishes one drawing in another's colour. Half floats share nothing, so pages and covers are drawn in them and
/// brought to 8 bits after.
enum HalfFloats {
    /// An opaque bitmap to draw in, which blends as an sRGB one does.
    static func context(width: Int, height: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.extendedSRGB) else { return nil }
        let format = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue | CGBitmapInfo.floatComponents.rawValue
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 16, bytesPerRow: 0, space: space, bitmapInfo: format)
    }

    /// What was drawn in `context`, in 8 bits a channel. Colours past sRGB are brought into it.
    static func image(from context: CGContext) -> CGImage? {
        guard let data = context.data else { return nil }
        return vImage_Buffer(halfFloats: data, width: context.width, height: context.height, rowBytes: context.bytesPerRow).inEightBits(opaque: true)
    }
}

extension CGImage {
    /// A picture drawn in half floats, in 8 bits a channel. It stays as it is when it has colours past sRGB or isn't laid out as `HalfFloats` has it.
    var inEightBits: CGImage {
        guard bitsPerComponent == 16, bitmapInfo.contains(.floatComponents), byteOrderInfo == .order16Little, colorSpace?.name == CGColorSpace.extendedSRGB,
              alphaInfo == .noneSkipLast || alphaInfo == .premultipliedLast, let data = dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { return self }
        return withExtendedLifetime(data) {
            let deep = vImage_Buffer(halfFloats: UnsafeMutableRawPointer(mutating: bytes), width: width, height: height, rowBytes: bytesPerRow)
            return deep.goesPastSRGB ? self : deep.inEightBits(opaque: alphaInfo == .noneSkipLast) ?? self
        }
    }
}

private extension vImage_Buffer {
    /// Four channels a pixel, each a pixel of its own here.
    init(halfFloats data: UnsafeMutableRawPointer, width: Int, height: Int, rowBytes: Int) {
        self.init(data: data, height: vImagePixelCount(height), width: vImagePixelCount(width * 4), rowBytes: rowBytes)
    }

    func inEightBits(opaque: Bool) -> CGImage? {
        let format = (opaque ? CGImageAlphaInfo.noneSkipFirst : .premultipliedFirst).rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: Int(width) / 4, height: Int(height), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: format)
        else { return nil }
        var deep = self, flat = vImage_Buffer(data: ctx.data, height: height, width: width, rowBytes: ctx.bytesPerRow)
        let flags = vImage_Flags(kvImageDoNotTile)
        guard vImageConvert_Planar16FtoPlanar8(&deep, &flat, flags) == kvImageNoError else { return nil }
        flat.width /= 4
        guard vImagePermuteChannels_ARGB8888(&flat, &flat, [2, 1, 0, 3], flags) == kvImageNoError else { return nil }
        return ctx.makeImage()
    }

    /// Whether anything lies further outside 0 to 1 than 8 bits would round away.
    var goesPastSRGB: Bool {
        var line = [Float](repeating: 0, count: Int(width))
        return (0..<Int(height)).contains { y in
            var from = vImage_Buffer(data: data + y * rowBytes, height: 1, width: width, rowBytes: rowBytes)
            line.withUnsafeMutableBytes { floats in
                var to = vImage_Buffer(data: floats.baseAddress, height: 1, width: width, rowBytes: floats.count)
                vImageConvert_Planar16FtoPlanarF(&from, &to, vImage_Flags(kvImageDoNotTile))
            }
            return vDSP.minimum(line) < -0.002 || vDSP.maximum(line) > 1.002
        }
    }
}

extension CGPDFPage {
    /// Whether the page may be drawn in see-through or blended colours: a graphics state it can use, or one that a form or
    /// pattern on it can, has an opacity under 1 or a blend mode.
    var isSeeThrough: Bool {
        var seen: Set<CGPDFDictionaryRef> = [], waiting: [CGPDFDictionaryRef] = [], node = dictionary
        // A page without resources of its own has those of the nearest parent with some.
        while let here = node, waiting.isEmpty, seen.insert(here).inserted {
            if let resources = Self.dictionary("Resources", in: here) { waiting = [resources] }
            node = Self.dictionary("Parent", in: here)
        }
        while let resources = waiting.popLast() {
            guard seen.insert(resources).inserted else { continue }
            if Self.entries("ExtGState", in: resources).contains(where: Self.isSeeThrough) { return true }
            for object in Self.entries("XObject", in: resources) + Self.entries("Pattern", in: resources) {
                var stream: CGPDFStreamRef?
                guard CGPDFObjectGetValue(object, .stream, &stream), let stream, let form = CGPDFStreamGetDictionary(stream),
                      let inner = Self.dictionary("Resources", in: form) else { continue }
                waiting.append(inner)
            }
        }
        return false
    }

    private static func isSeeThrough(_ object: CGPDFObjectRef) -> Bool {
        var state: CGPDFDictionaryRef?, blend: CGPDFObjectRef?, name: UnsafePointer<CChar>?
        guard CGPDFObjectGetValue(object, .dictionary, &state), let state else { return false }
        for key in ["ca", "CA"] {
            var opacity: CGPDFReal = 1
            if CGPDFDictionaryGetNumber(state, key, &opacity), opacity < 1 { return true }
        }
        guard CGPDFDictionaryGetObject(state, "BM", &blend), let blend else { return false }
        // It can also be a list of modes to choose from.
        guard CGPDFObjectGetValue(blend, .name, &name), let name else { return true }
        return !["Normal", "Compatible"].contains(String(cString: name))
    }

    private static func dictionary(_ key: String, in dictionary: CGPDFDictionaryRef) -> CGPDFDictionaryRef? {
        var found: CGPDFDictionaryRef?
        return CGPDFDictionaryGetDictionary(dictionary, key, &found) ? found : nil
    }

    private static func entries(_ key: String, in resources: CGPDFDictionaryRef) -> [CGPDFObjectRef] {
        guard let list = dictionary(key, in: resources) else { return [] }
        var found: [CGPDFObjectRef] = []
        CGPDFDictionaryApplyBlock(list, { _, object, _ in
            found.append(object)
            return true
        }, nil)
        return found
    }
}
