import AdigaFoundation

public enum PaintStyle: Hashable, Sendable {
    case fill
    case stroke
}

public enum StrokeCap: Hashable, Sendable {
    case butt
    case round
    case square
}

public enum StrokeJoin: Hashable, Sendable {
    case miter
    case round
    case bevel
}

/// How a shape is drawn: color, fill or stroke, and stroke geometry.
public struct Paint: Hashable, Sendable {
    public var color: Color
    public var style: PaintStyle
    public var strokeWidth: Double
    public var strokeCap: StrokeCap
    public var strokeJoin: StrokeJoin
    public var isAntiAlias: Bool
    public var shader: Shader?

    public init(
        color: Color = .black,
        style: PaintStyle = .fill,
        strokeWidth: Double = 1,
        strokeCap: StrokeCap = .butt,
        strokeJoin: StrokeJoin = .miter,
        isAntiAlias: Bool = true,
        shader: Shader? = nil
    ) {
        self.color = color
        self.style = style
        self.strokeWidth = strokeWidth
        self.strokeCap = strokeCap
        self.strokeJoin = strokeJoin
        self.isAntiAlias = isAntiAlias
        self.shader = shader
    }
}
