import Adiga
import AdigaCupertino
import AdigaMaterial

/// One screen with a control from each family: core text, Material and Cupertino. Each control keeps its value in
/// `@State`, so the gallery shows the same behaviour the package tests check.
@MainActor
struct GalleryApp: ComponentWidget {
    var key: Key? = nil
    @State var materialOn = false
    @State var checked = false
    @State var volume = 0.4
    @State var colour: Int? = nil
    @State var cupertinoOn = true
    @State var tab = 0
    @State var materialPresses = 0
    @State var cupertinoPresses = 0

    func build(context: any BuildContext) -> any Widget {
        MaterialTheme(child: CupertinoTheme(child: Column(children: [
            CupertinoNavigationBar("Gallery"),
            Padding(padding: EdgeInsets(top: 0, left: 16, bottom: 0, right: 16), child: Column(children: [
            Padding(padding: EdgeInsets(top: 8, left: 0, bottom: 8, right: 0), child: Text("Material")),
            Button("Filled", style: .filled, onPressed: { [self] in materialPresses += 1 }),
            Padding(padding: EdgeInsets(top: 4, left: 0, bottom: 4, right: 0), child: Text("Presses: \(materialPresses)")),
            Switch(value: materialOn, label: "Notifications", onChanged: { [self] on in materialOn = on }),
            Checkbox(checked: checked, label: "Accept terms", onChanged: { [self] on in checked = on }),
            Slider(value: volume, label: "Volume", onChanged: { [self] v in volume = v }),
            Dropdown(options: ["Red", "Blue"], selected: colour, placeholder: "Colour",
                             onChanged: { [self] index in colour = index }),
            Divider(),
            Card(child: ListTile("Card with a list tile", subtitle: "Tap to count",
                                                 onTap: { [self] in materialPresses += 1 })),
            Padding(padding: EdgeInsets(top: 8, left: 0, bottom: 8, right: 0), child: Text("Cupertino")),
            CupertinoButton("Plain", onPressed: { [self] in cupertinoPresses += 1 }),
            Padding(padding: EdgeInsets(top: 4, left: 0, bottom: 4, right: 0), child: Text("Presses: \(cupertinoPresses)")),
            CupertinoSwitch(value: cupertinoOn, onChanged: { [self] on in cupertinoOn = on }),
            Tabs(labels: ["One", "Two"], selected: tab,
                         bodies: [Text("Body one"), Text("Body two")],
                         onSelected: { [self] index in tab = index }),
            ])),
        ])))
    }
}
