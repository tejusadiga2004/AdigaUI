import AdigaFoundation

public enum PictureCodecError: Error, Equatable, Sendable {
    case badMagic
    case unsupportedVersion(UInt8)
    case truncated
    case badTag(UInt8)
    case malformed(String)
    case trailingBytes
}

/// Compact binary encoding of a `Picture` (E2-S3-T1).
///
/// Layout: the magic bytes `ADPL`, a version byte, a varint command count, then one tagged record per command.
/// Counts and color values are LEB128 varints. Coordinates and other reals are 8-byte little-endian
/// IEEE-754 bit patterns, so decoding is exact. There are no field names. Tag 13 is `drawShadow`: path, color
/// (varint), offset dx and dy, then blurRadius.
public enum PictureCodec {
    public static let version: UInt8 = 2
    static let magic: [UInt8] = [0x41, 0x44, 0x50, 0x4C]  // "ADPL"

    public static func encode(_ picture: Picture) -> [UInt8] {
        var w = Writer()
        w.bytes += magic
        w.u8(version)
        w.varint(UInt64(picture.commands.count))
        for command in picture.commands {
            w.command(command)
        }
        return w.bytes
    }

    public static func decode(_ bytes: [UInt8]) throws -> Picture {
        var r = Reader(bytes: bytes)
        guard try r.take(4) == magic else { throw PictureCodecError.badMagic }
        let v = try r.u8()
        guard v == version else { throw PictureCodecError.unsupportedVersion(v) }
        let count = try r.count()
        var commands: [DrawCommand] = []
        commands.reserveCapacity(count)
        for _ in 0..<count {
            commands.append(try r.command())
        }
        guard r.isAtEnd else { throw PictureCodecError.trailingBytes }
        return Picture(commands: commands)
    }
}

// MARK: - Text

private extension Writer {
    mutating func string(_ value: String) {
        let utf8 = Array(value.utf8)
        varint(UInt64(utf8.count))
        bytes.append(contentsOf: utf8)
    }

    mutating func textRun(_ run: TextRun) {
        string(run.text)
        if let family = run.style.fontFamily {
            u8(1)
            string(family)
        } else {
            u8(0)
        }
        double(run.style.fontSize)
        varint(UInt64(run.style.weight.value))
        u8(run.style.italic ? 1 : 0)
        color(run.style.color)
        double(run.width)
        double(run.height)
        if let limit = run.maxLines {
            u8(1)
            varint(UInt64(limit))
        } else {
            u8(0)
        }
        switch run.alignment {
        case .start: u8(0)
        case .center: u8(1)
        case .end: u8(2)
        }
        varint(UInt64(run.runs.count))
        for piece in run.runs {
            string(piece.text)
            textStyle(piece.style)
        }
    }

    /// The fields of a text style, in the order the reader expects.
    mutating func textStyle(_ style: TextStyle) {
        if let family = style.fontFamily {
            u8(1)
            string(family)
        } else {
            u8(0)
        }
        double(style.fontSize)
        varint(UInt64(style.weight.value))
        u8(style.italic ? 1 : 0)
        color(style.color)
    }
}

private extension Reader {
    mutating func string() throws -> String {
        let n = try count()
        let raw = try take(n)
        guard let value = String(bytes: raw, encoding: .utf8) else {
            throw PictureCodecError.malformed("text is not UTF-8")
        }
        return value
    }

    mutating func textRun() throws -> TextRun {
        let text = try string()
        let family: String? = try u8() == 1 ? try string() : nil
        let size = try double()
        let weight = FontWeight(Int(try varint()))
        let italic = try u8() == 1
        let textColor = try color()
        let width = try double()
        let height = try double()
        let maxLines: Int? = try u8() == 1 ? Int(try varint()) : nil
        let alignment: TextAlignment
        switch try u8() {
        case 0: alignment = .start
        case 1: alignment = .center
        case 2: alignment = .end
        default: throw PictureCodecError.malformed("unknown text alignment")
        }
        let runCount = Int(try varint())
        var runs: [StyledRun] = []
        for _ in 0..<runCount {
            let runText = try string()
            runs.append(StyledRun(text: runText, style: try textStyle()))
        }
        let style = TextStyle(
            fontFamily: family, fontSize: size, weight: weight, italic: italic, color: textColor)
        return TextRun(text: text, style: style, width: width, height: height,
                       maxLines: maxLines, alignment: alignment, runs: runs)
    }

    /// The fields of a text style, in the order `textRun` writes them.
    mutating func textStyle() throws -> TextStyle {
        let family: String? = try u8() == 1 ? try string() : nil
        let size = try double()
        let weight = FontWeight(Int(try varint()))
        let italic = try u8() == 1
        let textColor = try color()
        return TextStyle(fontFamily: family, fontSize: size, weight: weight, italic: italic, color: textColor)
    }
}

// MARK: - Writer

private struct Writer {
    var bytes: [UInt8] = []

    mutating func u8(_ value: UInt8) {
        bytes.append(value)
    }

    mutating func varint(_ value: UInt64) {
        var v = value
        repeat {
            var byte = UInt8(v & 0x7F)
            v >>= 7
            if v != 0 { byte |= 0x80 }
            bytes.append(byte)
        } while v != 0
    }

    mutating func double(_ value: Double) {
        let bits = value.bitPattern
        for shift in stride(from: 0, to: 64, by: 8) {
            bytes.append(UInt8((bits >> UInt64(shift)) & 0xFF))
        }
    }

    mutating func offset(_ o: Offset) {
        double(o.dx)
        double(o.dy)
    }

    mutating func rect(_ r: Rect) {
        double(r.left)
        double(r.top)
        double(r.right)
        double(r.bottom)
    }

    mutating func radius(_ r: Radius) {
        double(r.x)
        double(r.y)
    }

    mutating func rrect(_ rr: RRect) {
        rect(rr.rect)
        radius(rr.topLeft)
        radius(rr.topRight)
        radius(rr.bottomRight)
        radius(rr.bottomLeft)
    }

    mutating func color(_ c: Color) {
        varint(UInt64(c.value))
    }

    mutating func matrix(_ m: Matrix4) {
        for element in m.elements {
            double(element)
        }
    }

    mutating func realList(_ values: [Double]) {
        varint(UInt64(values.count))
        for v in values { double(v) }
    }

    mutating func colorList(_ values: [Color]) {
        varint(UInt64(values.count))
        for c in values { color(c) }
    }

    mutating func tile(_ t: TileMode) {
        switch t {
        case .clamp: u8(0)
        case .repeated: u8(1)
        case .mirror: u8(2)
        }
    }

    mutating func shader(_ s: Shader) {
        switch s {
        case let .linearGradient(from, to, colors, stops, tileMode):
            u8(0)
            offset(from)
            offset(to)
            colorList(colors)
            realList(stops)
            tile(tileMode)
        case let .radialGradient(center, radius, colors, stops, tileMode):
            u8(1)
            offset(center)
            double(radius)
            colorList(colors)
            realList(stops)
            tile(tileMode)
        case let .sweepGradient(center, startAngle, endAngle, colors, stops):
            u8(2)
            offset(center)
            double(startAngle)
            double(endAngle)
            colorList(colors)
            realList(stops)
        }
    }

    mutating func paint(_ p: Paint) {
        color(p.color)
        u8(p.style == .fill ? 0 : 1)
        double(p.strokeWidth)
        switch p.strokeCap {
        case .butt: u8(0)
        case .round: u8(1)
        case .square: u8(2)
        }
        switch p.strokeJoin {
        case .miter: u8(0)
        case .round: u8(1)
        case .bevel: u8(2)
        }
        u8(p.isAntiAlias ? 1 : 0)
        if let s = p.shader {
            u8(1)
            shader(s)
        } else {
            u8(0)
        }
    }

    mutating func path(_ p: Path) {
        varint(UInt64(p.verbs.count))
        for verb in p.verbs {
            switch verb {
            case .move(let a):
                u8(0)
                offset(a)
            case .line(let a):
                u8(1)
                offset(a)
            case .quadratic(let c, let e):
                u8(2)
                offset(c)
                offset(e)
            case .cubic(let c1, let c2, let e):
                u8(3)
                offset(c1)
                offset(c2)
                offset(e)
            case .close:
                u8(4)
            }
        }
        u8(p.fillRule == .evenOdd ? 1 : 0)
    }

    mutating func colorFilter(_ f: ColorFilter?) {
        guard let f else {
            u8(0)
            return
        }
        u8(1)
        switch f {
        case .modulate(let c):
            u8(0)
            color(c)
        case .grayscale:
            u8(1)
        case .matrix(let m):
            u8(2)
            for v in m.prefix(20) { double(v) }
            for _ in m.count..<20 { double(0) }
        }
    }

    mutating func imageFilter(_ f: ImageFilter?) {
        guard let f else {
            u8(0)
            return
        }
        u8(1)
        switch f {
        case let .blur(sigmaX, sigmaY):
            double(sigmaX)
            double(sigmaY)
        }
    }

    mutating func effects(_ e: LayerEffects) {
        double(e.opacity)
        colorFilter(e.colorFilter)
        imageFilter(e.imageFilter)
        imageFilter(e.backdropFilter)
    }

    mutating func command(_ c: DrawCommand) {
        switch c {
        case .save:
            u8(0)
        case .restore:
            u8(1)
        case .translate(let o):
            u8(2)
            offset(o)
        case .clipRect(let r):
            u8(3)
            rect(r)
        case .clipRRect(let rr):
            u8(4)
            rrect(rr)
        case .drawColor(let col):
            u8(5)
            color(col)
        case .drawRect(let r, let p):
            u8(6)
            rect(r)
            paint(p)
        case .drawRRect(let rr, let p):
            u8(7)
            rrect(rr)
            paint(p)
        case .drawPath(let pa, let p):
            u8(8)
            path(pa)
            paint(p)
        case .saveLayer(let e):
            u8(9)
            effects(e)
        case .clipPath(let pa):
            u8(10)
            path(pa)
        case .transform(let m):
            u8(11)
            matrix(m)
        case .drawImage(let image, let r):
            u8(12)
            varint(UInt64(image.width))
            varint(UInt64(image.height))
            bytes.append(contentsOf: image.rgba)
            rect(r)
        case .drawShadow(let pa, let shadow):
            u8(13)
            path(pa)
            color(shadow.color)
            offset(shadow.offset)
            double(shadow.blurRadius)
        case .drawText(let run):
            u8(14)
            textRun(run)
        case .drawImageTiled(let image, let tile, let area, let repeatMode, let quality):
            u8(15)
            varint(UInt64(image.width))
            varint(UInt64(image.height))
            bytes.append(contentsOf: image.rgba)
            rect(tile)
            rect(area)
            u8(imageRepeatCode(repeatMode))
            u8(imageQualityCode(quality))
        }
    }
}

// MARK: - Reader

private struct Reader {
    let bytes: [UInt8]
    var index = 0

    init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    var isAtEnd: Bool { index == bytes.count }

    mutating func take(_ n: Int) throws -> [UInt8] {
        guard n >= 0, bytes.count - index >= n else { throw PictureCodecError.truncated }
        let out = Array(bytes[index..<(index + n)])
        index += n
        return out
    }

    mutating func u8() throws -> UInt8 {
        guard index < bytes.count else { throw PictureCodecError.truncated }
        let b = bytes[index]
        index += 1
        return b
    }

    mutating func varint() throws -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            let b = try u8()
            guard shift < 64 else { throw PictureCodecError.malformed("varint longer than 64 bits") }
            result |= UInt64(b & 0x7F) << shift
            if b & 0x80 == 0 { return result }
            shift += 7
        }
    }

    /// Element count. Bounded by the bytes left, so a corrupt count cannot force a huge allocation.
    mutating func count() throws -> Int {
        let n = try varint()
        guard n <= UInt64(bytes.count - index) else { throw PictureCodecError.truncated }
        return Int(n)
    }

    mutating func double() throws -> Double {
        var bits: UInt64 = 0
        for shift in stride(from: 0, to: 64, by: 8) {
            let b = try u8()
            bits |= UInt64(b) << UInt64(shift)
        }
        return Double(bitPattern: bits)
    }

    mutating func offset() throws -> Offset {
        let dx = try double()
        let dy = try double()
        return Offset(dx: dx, dy: dy)
    }

    mutating func rect() throws -> Rect {
        let l = try double()
        let t = try double()
        let r = try double()
        let b = try double()
        return Rect(left: l, top: t, right: r, bottom: b)
    }

    mutating func radius() throws -> Radius {
        let x = try double()
        let y = try double()
        return Radius(x: x, y: y)
    }

    mutating func rrect() throws -> RRect {
        let rc = try rect()
        let tl = try radius()
        let tr = try radius()
        let br = try radius()
        let bl = try radius()
        return RRect(rect: rc, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl)
    }

    mutating func color() throws -> Color {
        let v = try varint()
        guard v <= UInt64(UInt32.max) else { throw PictureCodecError.malformed("color out of range") }
        return Color(value: UInt32(v))
    }

    mutating func matrix() throws -> Matrix4 {
        var elements: [Double] = []
        elements.reserveCapacity(16)
        for _ in 0..<16 {
            elements.append(try double())
        }
        return Matrix4(elements: elements)
    }

    mutating func realList() throws -> [Double] {
        let n = try count()
        var out: [Double] = []
        out.reserveCapacity(n)
        for _ in 0..<n { out.append(try double()) }
        return out
    }

    mutating func colorList() throws -> [Color] {
        let n = try count()
        var out: [Color] = []
        out.reserveCapacity(n)
        for _ in 0..<n { out.append(try color()) }
        return out
    }

    mutating func tile() throws -> TileMode {
        switch try u8() {
        case 0: return .clamp
        case 1: return .repeated
        case 2: return .mirror
        case let t: throw PictureCodecError.badTag(t)
        }
    }

    /// Reads the color and stop lists of a gradient and checks that they agree, as `Shader` requires.
    mutating func gradientStops() throws -> (colors: [Color], stops: [Double]) {
        let colors = try colorList()
        let stops = try realList()
        guard !colors.isEmpty, colors.count == stops.count else {
            throw PictureCodecError.malformed("gradient needs one stop per color")
        }
        return (colors, stops)
    }

    mutating func shader() throws -> Shader {
        switch try u8() {
        case 0:
            let from = try offset()
            let to = try offset()
            let (colors, stops) = try gradientStops()
            let tileMode = try tile()
            return .linearGradient(from: from, to: to, colors: colors, stops: stops, tileMode: tileMode)
        case 1:
            let center = try offset()
            let radius = try double()
            let (colors, stops) = try gradientStops()
            let tileMode = try tile()
            return .radialGradient(center: center, radius: radius, colors: colors, stops: stops, tileMode: tileMode)
        case 2:
            let center = try offset()
            let start = try double()
            let end = try double()
            let (colors, stops) = try gradientStops()
            return .sweepGradient(center: center, startAngle: start, endAngle: end, colors: colors, stops: stops)
        case let t:
            throw PictureCodecError.badTag(t)
        }
    }

    mutating func paint() throws -> Paint {
        let paintColor = try color()
        let style: PaintStyle
        switch try u8() {
        case 0: style = .fill
        case 1: style = .stroke
        case let t: throw PictureCodecError.badTag(t)
        }
        let width = try double()
        let cap: StrokeCap
        switch try u8() {
        case 0: cap = .butt
        case 1: cap = .round
        case 2: cap = .square
        case let t: throw PictureCodecError.badTag(t)
        }
        let join: StrokeJoin
        switch try u8() {
        case 0: join = .miter
        case 1: join = .round
        case 2: join = .bevel
        case let t: throw PictureCodecError.badTag(t)
        }
        let antiAlias = try u8() != 0
        let hasShader = try u8() == 1
        var paintShader: Shader?
        if hasShader { paintShader = try shader() } else { paintShader = nil }
        return Paint(
            color: paintColor, style: style, strokeWidth: width, strokeCap: cap, strokeJoin: join,
            isAntiAlias: antiAlias, shader: paintShader)
    }

    mutating func path() throws -> Path {
        var p = Path()
        let n = try count()
        for _ in 0..<n {
            switch try u8() {
            case 0:
                p.moveTo(try offset())
            case 1:
                p.lineTo(try offset())
            case 2:
                let c = try offset()
                let e = try offset()
                p.quadraticTo(control: c, to: e)
            case 3:
                let c1 = try offset()
                let c2 = try offset()
                let e = try offset()
                p.cubicTo(control1: c1, control2: c2, to: e)
            case 4:
                p.close()
            case let t:
                throw PictureCodecError.badTag(t)
            }
        }
        switch try u8() {
        case 0: p.fillRule = .nonZero
        case 1: p.fillRule = .evenOdd
        case let t: throw PictureCodecError.badTag(t)
        }
        return p
    }

    mutating func colorFilter() throws -> ColorFilter? {
        guard try u8() == 1 else { return nil }
        switch try u8() {
        case 0: return .modulate(try color())
        case 1: return .grayscale
        case 2:
            var values: [Double] = []
            for _ in 0..<20 { values.append(try double()) }
            return .matrix(values)
        case let t: throw PictureCodecError.badTag(t)
        }
    }

    mutating func imageFilter() throws -> ImageFilter? {
        guard try u8() == 1 else { return nil }
        let sx = try double()
        let sy = try double()
        return .blur(sigmaX: sx, sigmaY: sy)
    }

    mutating func effects() throws -> LayerEffects {
        let opacity = try double()
        let filter = try colorFilter()
        let image = try imageFilter()
        let backdrop = try imageFilter()
        return LayerEffects(opacity: opacity, colorFilter: filter, imageFilter: image, backdropFilter: backdrop)
    }

    mutating func command() throws -> DrawCommand {
        switch try u8() {
        case 0: return .save
        case 1: return .restore
        case 2: return .translate(try offset())
        case 3: return .clipRect(try rect())
        case 4: return .clipRRect(try rrect())
        case 5: return .drawColor(try color())
        case 6:
            let r = try rect()
            return .drawRect(r, try paint())
        case 7:
            let rr = try rrect()
            return .drawRRect(rr, try paint())
        case 8:
            let p = try path()
            return .drawPath(p, try paint())
        case 9: return .saveLayer(try effects())
        case 10: return .clipPath(try path())
        case 11: return .transform(try matrix())
        case 12:
            let width = try varint()
            let height = try varint()
            let limit = UInt64(Int.max)
            guard width <= limit, height <= limit else {
                throw PictureCodecError.malformed("image dimensions overflow")
            }
            let (pixelCount, overflow) = width.multipliedReportingOverflow(by: height)
            guard !overflow, pixelCount <= UInt64.max / 4 else {
                throw PictureCodecError.malformed("image dimensions overflow")
            }
            let byteCount = pixelCount * 4
            guard byteCount <= UInt64(bytes.count - index) else { throw PictureCodecError.truncated }
            let end = index + Int(byteCount)
            let rgba = Array(bytes[index..<end])
            index = end
            let destination = try rect()
            return .drawImage(RasterImage(width: Int(width), height: Int(height), rgba: rgba), destination)
        case 13:
            let shadowPath = try path()
            let shadowColor = try color()
            let shadowOffset = try offset()
            let blur = try double()
            return .drawShadow(shadowPath, Shadow(color: shadowColor, offset: shadowOffset, blurRadius: blur))
        case 14:
            return .drawText(try textRun())
        case 15:
            let width = try varint()
            let height = try varint()
            let limit = UInt64(Int.max)
            guard width <= limit, height <= limit else {
                throw PictureCodecError.malformed("image dimensions overflow")
            }
            let (pixelCount, overflow) = width.multipliedReportingOverflow(by: height)
            guard !overflow, pixelCount <= UInt64.max / 4 else {
                throw PictureCodecError.malformed("image dimensions overflow")
            }
            let byteCount = pixelCount * 4
            guard byteCount <= UInt64(bytes.count - index) else { throw PictureCodecError.truncated }
            let end = index + Int(byteCount)
            let rgba = Array(bytes[index..<end])
            index = end
            let tile = try rect()
            let area = try rect()
            let repeatMode = try imageRepeat(try u8())
            let quality = try imageQuality(try u8())
            return .drawImageTiled(
                RasterImage(width: Int(width), height: Int(height), rgba: rgba),
                tile: tile, area: area, repetition: repeatMode, quality: quality)
        case let t: throw PictureCodecError.badTag(t)
        }
    }
}

/// The wire code of an `ImageRepeat`. Codes are fixed by the format; add new ones at the end.
private func imageRepeatCode(_ mode: ImageRepeat) -> UInt8 {
    switch mode {
    case .noRepeat: 0
    case .repeatX: 1
    case .repeatY: 2
    case .repeatXY: 3
    }
}

private func imageRepeat(_ code: UInt8) throws -> ImageRepeat {
    switch code {
    case 0: .noRepeat
    case 1: .repeatX
    case 2: .repeatY
    case 3: .repeatXY
    default: throw PictureCodecError.malformed("unknown image repeat \(code)")
    }
}

/// The wire code of an `ImageFilterQuality`.
private func imageQualityCode(_ quality: ImageFilterQuality) -> UInt8 {
    switch quality {
    case .nearest: 0
    case .linear: 1
    case .high: 2
    }
}

private func imageQuality(_ code: UInt8) throws -> ImageFilterQuality {
    switch code {
    case 0: .nearest
    case 1: .linear
    case 2: .high
    default: throw PictureCodecError.malformed("unknown image filter quality \(code)")
    }
}
