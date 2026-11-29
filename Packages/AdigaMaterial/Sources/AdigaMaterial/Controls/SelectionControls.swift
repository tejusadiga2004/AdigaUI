import Adiga

/// A Material 3 switch with an optional label (E20-S2-T3). Tapping the switch or its label reports the new value.
///
/// The switch is controlled: it shows `value`, and the app changes `value` in `onChanged`. The accessibility label
/// includes the state ("on" or "off"), since the framework has no toggled role yet.
public struct MaterialSwitch: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the switch is on.
    public var value: Bool
    /// Text shown beside the switch.
    public var label: String?
    /// Runs with the new value when the switch is tapped.
    public var onChanged: (@MainActor (Bool) -> Void)?

    /// Creates a switch.
    public init(
        value: Bool,
        label: String? = nil,
        key: Key? = nil,
        onChanged: (@MainActor (Bool) -> Void)? = nil
    ) {
        self.key = key
        self.value = value
        self.label = label
        self.onChanged = onChanged
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        let on = value
        let track = SizedBox(width: 52, height: 32, child: Stack(children: [
            DecoratedBox(color: on ? colors.primary : colors.surfaceVariant, cornerRadius: 16,
                         borderWidth: on ? 0 : 2, borderColor: colors.outline)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            DecoratedBox(color: on ? colors.onPrimary : colors.outline, cornerRadius: 12)
                .positioned(left: on ? 24 : 6, top: 4, width: 24, height: 24),
        ]))
        var content: [any Widget] = [track]
        if let label {
            var labelStyle = typography.bodyLarge
            labelStyle.color = colors.onSurface
            content.append(SizedBox(width: 12))
            content.append(Text(label, style: labelStyle))
        }
        var toggle: (@MainActor () -> Void)?
        if let handler = onChanged {
            toggle = { handler(!on) }
        }
        let row = GestureDetector(onTap: toggle, child: Row(children: content))
        let name = label ?? "Switch"
        return Semantics(label: "\(name), \(on ? "on" : "off")", role: .button, onTap: toggle, child: row)
    }
}

/// A Material 3 checkbox with an optional label (E20-S2-T3). Tapping it reports the new value.
public struct MaterialCheckbox: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the box is checked.
    public var checked: Bool
    /// Text shown beside the box.
    public var label: String?
    /// Runs with the new value when the box is tapped.
    public var onChanged: (@MainActor (Bool) -> Void)?

    /// Creates a checkbox.
    public init(
        checked: Bool,
        label: String? = nil,
        key: Key? = nil,
        onChanged: (@MainActor (Bool) -> Void)? = nil
    ) {
        self.key = key
        self.checked = checked
        self.label = label
        self.onChanged = onChanged
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        let on = checked
        var mark = typography.labelLarge
        mark.color = colors.onPrimary
        var boxLayers: [any Widget] = [
            DecoratedBox(color: on ? colors.primary : .transparent, cornerRadius: 2,
                         borderWidth: on ? 0 : 2, borderColor: colors.outline)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
        ]
        if on {
            boxLayers.append(Text("✓", style: mark).positioned(left: 3, top: 0, width: 12, height: 18))
        }
        let box = SizedBox(width: 18, height: 18, child: Stack(children: boxLayers))
        var content: [any Widget] = [box]
        if let label {
            var labelStyle = typography.bodyLarge
            labelStyle.color = colors.onSurface
            content.append(SizedBox(width: 12))
            content.append(Text(label, style: labelStyle))
        }
        var toggle: (@MainActor () -> Void)?
        if let handler = onChanged {
            toggle = { handler(!on) }
        }
        let row = GestureDetector(onTap: toggle, child: Row(children: content))
        let name = label ?? "Checkbox"
        return Semantics(label: "\(name), \(on ? "checked" : "unchecked")", role: .button, onTap: toggle, child: row)
    }
}

/// A Material 3 radio button with an optional label (E20-S2-T3). Tapping an unselected radio reports its selection.
///
/// Radios are controlled: put one per choice, and select the chosen one in `onSelected`.
public struct MaterialRadio: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether this choice is selected.
    public var selected: Bool
    /// Text shown beside the radio.
    public var label: String?
    /// Runs when the radio is tapped while unselected.
    public var onSelected: (@MainActor () -> Void)?

    /// Creates a radio button.
    public init(
        selected: Bool,
        label: String? = nil,
        key: Key? = nil,
        onSelected: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.selected = selected
        self.label = label
        self.onSelected = onSelected
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        let on = selected
        let ring = SizedBox(width: 20, height: 20, child: Stack(children: [
            DecoratedBox(color: .transparent, cornerRadius: 10, borderWidth: 2,
                         borderColor: on ? colors.primary : colors.onSurfaceVariant)
                .positioned(left: 0, top: 0, right: 0, bottom: 0),
            DecoratedBox(color: on ? colors.primary : .transparent, cornerRadius: 5)
                .positioned(left: 5, top: 5, width: 10, height: 10),
        ]))
        var content: [any Widget] = [ring]
        if let label {
            var labelStyle = typography.bodyLarge
            labelStyle.color = colors.onSurface
            content.append(SizedBox(width: 12))
            content.append(Text(label, style: labelStyle))
        }
        let select: (@MainActor () -> Void)? = on ? nil : onSelected
        let row = GestureDetector(onTap: select, child: Row(children: content))
        let name = label ?? "Option"
        return Semantics(label: "\(name), \(on ? "selected" : "not selected")", role: .button, onTap: select, child: row)
    }
}
