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

/// How a shape's pixels combine with what is already on the canvas.
public enum BlendMode: Hashable, Sendable {
    /// Draws over the existing pixels (the default).
    case srcOver
    /// Replaces the pixels in the shape with transparent ones. `NativeWidget` uses it to cut a hole in the frame.
    /// Both the Skia and the software backends support it.
    case clear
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
    public var blendMode: BlendMode

    public init(
        color: Color = .black,
        style: PaintStyle = .fill,
        strokeWidth: Double = 1,
        strokeCap: StrokeCap = .butt,
        strokeJoin: StrokeJoin = .miter,
        isAntiAlias: Bool = true,
        shader: Shader? = nil,
        blendMode: BlendMode = .srcOver
    ) {
        self.color = color
        self.style = style
        self.strokeWidth = strokeWidth
        self.strokeCap = strokeCap
        self.strokeJoin = strokeJoin
        self.isAntiAlias = isAntiAlias
        self.shader = shader
        self.blendMode = blendMode
    }
}
