import Adiga

/// A Cupertino navigation bar: a centred title between optional leading and trailing widgets (E20-S3-T2).
///
/// The bar is 44 points tall on the window's background, with a hairline below it. The title is centred between the
/// leading and trailing widgets. It shows one line and ends in an ellipsis when it is too long. The title is set
/// in the body style at semibold weight, the style of iOS navigation titles.
///
/// Limit: the title is centred in the space left between the two sides, so it is off-centre when the sides differ in width.
public struct CupertinoNavigationBar: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The title, centred in the bar.
    public var title: String
    /// A widget at the leading edge, such as a back button, or nil.
    public var leading: (any Widget)?
    /// A widget at the trailing edge, such as a button, or nil.
    public var trailing: (any Widget)?

    /// Creates a navigation bar.
    public init(_ title: String, key: Key? = nil, leading: (any Widget)? = nil, trailing: (any Widget)? = nil) {
        self.key = key
        self.title = title
        self.leading = leading
        self.trailing = trailing
    }

    public func build(context: any BuildContext) -> any Widget {
        let theme = context.cupertinoTheme
        var titleStyle = theme.body
        titleStyle.weight = .semibold
        titleStyle.color = theme.label

        var children: [any Widget] = []
        if let leading {
            children.append(leading)
        }
        // Centred vertically in the 44-point bar: a tight 44-point box around a centred title.
        children.append(SizedBox(height: 44, child: Center(child: Text(title, style: titleStyle).lineLimit(1))).expanded())
        if let trailing {
            children.append(trailing)
        }
        let row = Padding(padding: EdgeInsets(top: 0, left: 16, bottom: 0, right: 16), child: Row(children: children))
        // mainAxisSize .min: the bar is 45 points tall, not the whole window.
        return Column(mainAxisSize: .min, children: [
            SizedBox(height: 44, child: row),
            SizedBox(height: 1, child: ColoredBox(color: CupertinoColors.separator)),
        ])
    }
}
