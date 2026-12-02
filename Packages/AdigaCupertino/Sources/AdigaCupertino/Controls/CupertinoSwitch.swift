import Adiga

/// A Cupertino switch (E20-S3-T1): a 51 by 31 point track, green when on, with a white thumb.
///
/// The switch is controlled: it shows `value`, and tapping it reports the opposite value through `onChanged`. Screen
/// readers get the switch role and its on or off state.
public struct CupertinoSwitch: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the switch is on.
    public var value: Bool
    /// Runs with the new value when the switch is tapped.
    public var onChanged: (@MainActor (Bool) -> Void)?

    /// Creates a switch.
    public init(key: Key? = nil, value: Bool, onChanged: (@MainActor (Bool) -> Void)? = nil) {
        self.key = key
        self.value = value
        self.onChanged = onChanged
    }

    public func build(context: any BuildContext) -> any Widget {
        let on = value
        let theme = context.cupertinoTheme
        let track = SizedBox(width: 51, height: 31, child: Stack(children: [
            DecoratedBox(color: on ? theme.switchOnTrack : theme.switchOffTrack, cornerRadius: 15.5)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            DecoratedBox(color: CupertinoColors.white, cornerRadius: 13.5)
                .positioned(left: on ? 22 : 2, top: 2, width: 27, height: 27),
        ]))

        var toggle: (@MainActor () -> Void)?
        if let handler = onChanged {
            toggle = { handler(!on) }
        }
        let tappable = GestureDetector(onTap: toggle, child: track)
        return Semantics(label: "Switch", role: .toggle, onTap: toggle, toggled: on, child: tappable)
    }
}
