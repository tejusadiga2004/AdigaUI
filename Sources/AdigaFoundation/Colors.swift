// Generated from Flutter's packages/flutter/lib/src/material/colors.dart (BSD-3-Clause), the Material
// palette. Values are the same ARGB constants. Regenerate rather than edit by hand.

/// A Material shade set, such as `Swatches.red`: ten shades from 50 to 900.
public struct MaterialSwatch: Hashable, Sendable {
    public let shade50: Color
    public let shade100: Color
    public let shade200: Color
    public let shade300: Color
    public let shade400: Color
    public let shade500: Color
    public let shade600: Color
    public let shade700: Color
    public let shade800: Color
    public let shade900: Color
}

/// A Material accent shade set, such as `Swatches.redAccent`: shades 100, 200, 400 and 700.
public struct MaterialAccentSwatch: Hashable, Sendable {
    public let shade100: Color
    public let shade200: Color
    public let shade400: Color
    public let shade700: Color
}

/// The Material palette's named colours, with the same names as Flutter's `Colors` class.
///
/// `Colors.blue` is the base colour (shade 500). `Colors.blueAccent` is the accent base (shade A200). The shades are in
/// `Swatches`:
///
/// ```swift
/// ColoredBox(color: Colors.blue)
/// ColoredBox(color: Swatches.blue.shade100)
/// ColoredBox(color: Colors.black54)
/// ```
public enum Colors {
    /// Flutter's `Colors.transparent`.
    public static let transparent = Color(value: 0x00000000)
    /// Flutter's `Colors.black`.
    public static let black = Color(value: 0xFF000000)
    /// Flutter's `Colors.black87`.
    public static let black87 = Color(value: 0xDD000000)
    /// Flutter's `Colors.black54`.
    public static let black54 = Color(value: 0x8A000000)
    /// Flutter's `Colors.black45`.
    public static let black45 = Color(value: 0x73000000)
    /// Flutter's `Colors.black38`.
    public static let black38 = Color(value: 0x61000000)
    /// Flutter's `Colors.black26`.
    public static let black26 = Color(value: 0x42000000)
    /// Flutter's `Colors.black12`.
    public static let black12 = Color(value: 0x1F000000)
    /// Flutter's `Colors.white`.
    public static let white = Color(value: 0xFFFFFFFF)
    /// Flutter's `Colors.white70`.
    public static let white70 = Color(value: 0xB3FFFFFF)
    /// Flutter's `Colors.white60`.
    public static let white60 = Color(value: 0x99FFFFFF)
    /// Flutter's `Colors.white54`.
    public static let white54 = Color(value: 0x8AFFFFFF)
    /// Flutter's `Colors.white38`.
    public static let white38 = Color(value: 0x62FFFFFF)
    /// Flutter's `Colors.white30`.
    public static let white30 = Color(value: 0x4DFFFFFF)
    /// Flutter's `Colors.white24`.
    public static let white24 = Color(value: 0x3DFFFFFF)
    /// Flutter's `Colors.white12`.
    public static let white12 = Color(value: 0x1FFFFFFF)
    /// Flutter's `Colors.white10`.
    public static let white10 = Color(value: 0x1AFFFFFF)

    /// Flutter's `Colors.red`.
    public static let red = Color(value: 0xFFF44336)
    /// Flutter's `Colors.redAccent`.
    public static let redAccent = Color(value: 0xFFFF5252)
    /// Flutter's `Colors.pink`.
    public static let pink = Color(value: 0xFFE91E63)
    /// Flutter's `Colors.pinkAccent`.
    public static let pinkAccent = Color(value: 0xFFFF4081)
    /// Flutter's `Colors.purple`.
    public static let purple = Color(value: 0xFF9C27B0)
    /// Flutter's `Colors.purpleAccent`.
    public static let purpleAccent = Color(value: 0xFFE040FB)
    /// Flutter's `Colors.deepPurple`.
    public static let deepPurple = Color(value: 0xFF673AB7)
    /// Flutter's `Colors.deepPurpleAccent`.
    public static let deepPurpleAccent = Color(value: 0xFF7C4DFF)
    /// Flutter's `Colors.indigo`.
    public static let indigo = Color(value: 0xFF3F51B5)
    /// Flutter's `Colors.indigoAccent`.
    public static let indigoAccent = Color(value: 0xFF536DFE)
    /// Flutter's `Colors.blue`.
    public static let blue = Color(value: 0xFF2196F3)
    /// Flutter's `Colors.blueAccent`.
    public static let blueAccent = Color(value: 0xFF448AFF)
    /// Flutter's `Colors.lightBlue`.
    public static let lightBlue = Color(value: 0xFF03A9F4)
    /// Flutter's `Colors.lightBlueAccent`.
    public static let lightBlueAccent = Color(value: 0xFF40C4FF)
    /// Flutter's `Colors.cyan`.
    public static let cyan = Color(value: 0xFF00BCD4)
    /// Flutter's `Colors.cyanAccent`.
    public static let cyanAccent = Color(value: 0xFF18FFFF)
    /// Flutter's `Colors.teal`.
    public static let teal = Color(value: 0xFF009688)
    /// Flutter's `Colors.tealAccent`.
    public static let tealAccent = Color(value: 0xFF64FFDA)
    /// Flutter's `Colors.green`.
    public static let green = Color(value: 0xFF4CAF50)
    /// Flutter's `Colors.greenAccent`.
    public static let greenAccent = Color(value: 0xFF69F0AE)
    /// Flutter's `Colors.lightGreen`.
    public static let lightGreen = Color(value: 0xFF8BC34A)
    /// Flutter's `Colors.lightGreenAccent`.
    public static let lightGreenAccent = Color(value: 0xFFB2FF59)
    /// Flutter's `Colors.lime`.
    public static let lime = Color(value: 0xFFCDDC39)
    /// Flutter's `Colors.limeAccent`.
    public static let limeAccent = Color(value: 0xFFEEFF41)
    /// Flutter's `Colors.yellow`.
    public static let yellow = Color(value: 0xFFFFEB3B)
    /// Flutter's `Colors.yellowAccent`.
    public static let yellowAccent = Color(value: 0xFFFFFF00)
    /// Flutter's `Colors.amber`.
    public static let amber = Color(value: 0xFFFFC107)
    /// Flutter's `Colors.amberAccent`.
    public static let amberAccent = Color(value: 0xFFFFD740)
    /// Flutter's `Colors.orange`.
    public static let orange = Color(value: 0xFFFF9800)
    /// Flutter's `Colors.orangeAccent`.
    public static let orangeAccent = Color(value: 0xFFFFAB40)
    /// Flutter's `Colors.deepOrange`.
    public static let deepOrange = Color(value: 0xFFFF5722)
    /// Flutter's `Colors.deepOrangeAccent`.
    public static let deepOrangeAccent = Color(value: 0xFFFF6E40)
    /// Flutter's `Colors.brown`.
    public static let brown = Color(value: 0xFF795548)
    /// Flutter's `Colors.grey`.
    public static let grey = Color(value: 0xFF9E9E9E)
    /// Flutter's `Colors.blueGrey`.
    public static let blueGrey = Color(value: 0xFF607D8B)
}

/// The shade sets of the Material palette: `Swatches.blue.shade100`, as in Flutter's `Colors.blue.shade100`.
public enum Swatches {
    /// Flutter's `Colors.red` shades.
    public static let red = MaterialSwatch(
        shade50: Color(value: 0xFFFFEBEE),
        shade100: Color(value: 0xFFFFCDD2),
        shade200: Color(value: 0xFFEF9A9A),
        shade300: Color(value: 0xFFE57373),
        shade400: Color(value: 0xFFEF5350),
        shade500: Color(value: 0xFFF44336),
        shade600: Color(value: 0xFFE53935),
        shade700: Color(value: 0xFFD32F2F),
        shade800: Color(value: 0xFFC62828),
        shade900: Color(value: 0xFFB71C1C),
    )
    /// Flutter's `Colors.redAccent` shades.
    public static let redAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFF8A80),
        shade200: Color(value: 0xFFFF5252),
        shade400: Color(value: 0xFFFF1744),
        shade700: Color(value: 0xFFD50000),
    )
    /// Flutter's `Colors.pink` shades.
    public static let pink = MaterialSwatch(
        shade50: Color(value: 0xFFFCE4EC),
        shade100: Color(value: 0xFFF8BBD0),
        shade200: Color(value: 0xFFF48FB1),
        shade300: Color(value: 0xFFF06292),
        shade400: Color(value: 0xFFEC407A),
        shade500: Color(value: 0xFFE91E63),
        shade600: Color(value: 0xFFD81B60),
        shade700: Color(value: 0xFFC2185B),
        shade800: Color(value: 0xFFAD1457),
        shade900: Color(value: 0xFF880E4F),
    )
    /// Flutter's `Colors.pinkAccent` shades.
    public static let pinkAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFF80AB),
        shade200: Color(value: 0xFFFF4081),
        shade400: Color(value: 0xFFF50057),
        shade700: Color(value: 0xFFC51162),
    )
    /// Flutter's `Colors.purple` shades.
    public static let purple = MaterialSwatch(
        shade50: Color(value: 0xFFF3E5F5),
        shade100: Color(value: 0xFFE1BEE7),
        shade200: Color(value: 0xFFCE93D8),
        shade300: Color(value: 0xFFBA68C8),
        shade400: Color(value: 0xFFAB47BC),
        shade500: Color(value: 0xFF9C27B0),
        shade600: Color(value: 0xFF8E24AA),
        shade700: Color(value: 0xFF7B1FA2),
        shade800: Color(value: 0xFF6A1B9A),
        shade900: Color(value: 0xFF4A148C),
    )
    /// Flutter's `Colors.purpleAccent` shades.
    public static let purpleAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFEA80FC),
        shade200: Color(value: 0xFFE040FB),
        shade400: Color(value: 0xFFD500F9),
        shade700: Color(value: 0xFFAA00FF),
    )
    /// Flutter's `Colors.deepPurple` shades.
    public static let deepPurple = MaterialSwatch(
        shade50: Color(value: 0xFFEDE7F6),
        shade100: Color(value: 0xFFD1C4E9),
        shade200: Color(value: 0xFFB39DDB),
        shade300: Color(value: 0xFF9575CD),
        shade400: Color(value: 0xFF7E57C2),
        shade500: Color(value: 0xFF673AB7),
        shade600: Color(value: 0xFF5E35B1),
        shade700: Color(value: 0xFF512DA8),
        shade800: Color(value: 0xFF4527A0),
        shade900: Color(value: 0xFF311B92),
    )
    /// Flutter's `Colors.deepPurpleAccent` shades.
    public static let deepPurpleAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFB388FF),
        shade200: Color(value: 0xFF7C4DFF),
        shade400: Color(value: 0xFF651FFF),
        shade700: Color(value: 0xFF6200EA),
    )
    /// Flutter's `Colors.indigo` shades.
    public static let indigo = MaterialSwatch(
        shade50: Color(value: 0xFFE8EAF6),
        shade100: Color(value: 0xFFC5CAE9),
        shade200: Color(value: 0xFF9FA8DA),
        shade300: Color(value: 0xFF7986CB),
        shade400: Color(value: 0xFF5C6BC0),
        shade500: Color(value: 0xFF3F51B5),
        shade600: Color(value: 0xFF3949AB),
        shade700: Color(value: 0xFF303F9F),
        shade800: Color(value: 0xFF283593),
        shade900: Color(value: 0xFF1A237E),
    )
    /// Flutter's `Colors.indigoAccent` shades.
    public static let indigoAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFF8C9EFF),
        shade200: Color(value: 0xFF536DFE),
        shade400: Color(value: 0xFF3D5AFE),
        shade700: Color(value: 0xFF304FFE),
    )
    /// Flutter's `Colors.blue` shades.
    public static let blue = MaterialSwatch(
        shade50: Color(value: 0xFFE3F2FD),
        shade100: Color(value: 0xFFBBDEFB),
        shade200: Color(value: 0xFF90CAF9),
        shade300: Color(value: 0xFF64B5F6),
        shade400: Color(value: 0xFF42A5F5),
        shade500: Color(value: 0xFF2196F3),
        shade600: Color(value: 0xFF1E88E5),
        shade700: Color(value: 0xFF1976D2),
        shade800: Color(value: 0xFF1565C0),
        shade900: Color(value: 0xFF0D47A1),
    )
    /// Flutter's `Colors.blueAccent` shades.
    public static let blueAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFF82B1FF),
        shade200: Color(value: 0xFF448AFF),
        shade400: Color(value: 0xFF2979FF),
        shade700: Color(value: 0xFF2962FF),
    )
    /// Flutter's `Colors.lightBlue` shades.
    public static let lightBlue = MaterialSwatch(
        shade50: Color(value: 0xFFE1F5FE),
        shade100: Color(value: 0xFFB3E5FC),
        shade200: Color(value: 0xFF81D4FA),
        shade300: Color(value: 0xFF4FC3F7),
        shade400: Color(value: 0xFF29B6F6),
        shade500: Color(value: 0xFF03A9F4),
        shade600: Color(value: 0xFF039BE5),
        shade700: Color(value: 0xFF0288D1),
        shade800: Color(value: 0xFF0277BD),
        shade900: Color(value: 0xFF01579B),
    )
    /// Flutter's `Colors.lightBlueAccent` shades.
    public static let lightBlueAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFF80D8FF),
        shade200: Color(value: 0xFF40C4FF),
        shade400: Color(value: 0xFF00B0FF),
        shade700: Color(value: 0xFF0091EA),
    )
    /// Flutter's `Colors.cyan` shades.
    public static let cyan = MaterialSwatch(
        shade50: Color(value: 0xFFE0F7FA),
        shade100: Color(value: 0xFFB2EBF2),
        shade200: Color(value: 0xFF80DEEA),
        shade300: Color(value: 0xFF4DD0E1),
        shade400: Color(value: 0xFF26C6DA),
        shade500: Color(value: 0xFF00BCD4),
        shade600: Color(value: 0xFF00ACC1),
        shade700: Color(value: 0xFF0097A7),
        shade800: Color(value: 0xFF00838F),
        shade900: Color(value: 0xFF006064),
    )
    /// Flutter's `Colors.cyanAccent` shades.
    public static let cyanAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFF84FFFF),
        shade200: Color(value: 0xFF18FFFF),
        shade400: Color(value: 0xFF00E5FF),
        shade700: Color(value: 0xFF00B8D4),
    )
    /// Flutter's `Colors.teal` shades.
    public static let teal = MaterialSwatch(
        shade50: Color(value: 0xFFE0F2F1),
        shade100: Color(value: 0xFFB2DFDB),
        shade200: Color(value: 0xFF80CBC4),
        shade300: Color(value: 0xFF4DB6AC),
        shade400: Color(value: 0xFF26A69A),
        shade500: Color(value: 0xFF009688),
        shade600: Color(value: 0xFF00897B),
        shade700: Color(value: 0xFF00796B),
        shade800: Color(value: 0xFF00695C),
        shade900: Color(value: 0xFF004D40),
    )
    /// Flutter's `Colors.tealAccent` shades.
    public static let tealAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFA7FFEB),
        shade200: Color(value: 0xFF64FFDA),
        shade400: Color(value: 0xFF1DE9B6),
        shade700: Color(value: 0xFF00BFA5),
    )
    /// Flutter's `Colors.green` shades.
    public static let green = MaterialSwatch(
        shade50: Color(value: 0xFFE8F5E9),
        shade100: Color(value: 0xFFC8E6C9),
        shade200: Color(value: 0xFFA5D6A7),
        shade300: Color(value: 0xFF81C784),
        shade400: Color(value: 0xFF66BB6A),
        shade500: Color(value: 0xFF4CAF50),
        shade600: Color(value: 0xFF43A047),
        shade700: Color(value: 0xFF388E3C),
        shade800: Color(value: 0xFF2E7D32),
        shade900: Color(value: 0xFF1B5E20),
    )
    /// Flutter's `Colors.greenAccent` shades.
    public static let greenAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFB9F6CA),
        shade200: Color(value: 0xFF69F0AE),
        shade400: Color(value: 0xFF00E676),
        shade700: Color(value: 0xFF00C853),
    )
    /// Flutter's `Colors.lightGreen` shades.
    public static let lightGreen = MaterialSwatch(
        shade50: Color(value: 0xFFF1F8E9),
        shade100: Color(value: 0xFFDCEDC8),
        shade200: Color(value: 0xFFC5E1A5),
        shade300: Color(value: 0xFFAED581),
        shade400: Color(value: 0xFF9CCC65),
        shade500: Color(value: 0xFF8BC34A),
        shade600: Color(value: 0xFF7CB342),
        shade700: Color(value: 0xFF689F38),
        shade800: Color(value: 0xFF558B2F),
        shade900: Color(value: 0xFF33691E),
    )
    /// Flutter's `Colors.lightGreenAccent` shades.
    public static let lightGreenAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFCCFF90),
        shade200: Color(value: 0xFFB2FF59),
        shade400: Color(value: 0xFF76FF03),
        shade700: Color(value: 0xFF64DD17),
    )
    /// Flutter's `Colors.lime` shades.
    public static let lime = MaterialSwatch(
        shade50: Color(value: 0xFFF9FBE7),
        shade100: Color(value: 0xFFF0F4C3),
        shade200: Color(value: 0xFFE6EE9C),
        shade300: Color(value: 0xFFDCE775),
        shade400: Color(value: 0xFFD4E157),
        shade500: Color(value: 0xFFCDDC39),
        shade600: Color(value: 0xFFC0CA33),
        shade700: Color(value: 0xFFAFB42B),
        shade800: Color(value: 0xFF9E9D24),
        shade900: Color(value: 0xFF827717),
    )
    /// Flutter's `Colors.limeAccent` shades.
    public static let limeAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFF4FF81),
        shade200: Color(value: 0xFFEEFF41),
        shade400: Color(value: 0xFFC6FF00),
        shade700: Color(value: 0xFFAEEA00),
    )
    /// Flutter's `Colors.yellow` shades.
    public static let yellow = MaterialSwatch(
        shade50: Color(value: 0xFFFFFDE7),
        shade100: Color(value: 0xFFFFF9C4),
        shade200: Color(value: 0xFFFFF59D),
        shade300: Color(value: 0xFFFFF176),
        shade400: Color(value: 0xFFFFEE58),
        shade500: Color(value: 0xFFFFEB3B),
        shade600: Color(value: 0xFFFDD835),
        shade700: Color(value: 0xFFFBC02D),
        shade800: Color(value: 0xFFF9A825),
        shade900: Color(value: 0xFFF57F17),
    )
    /// Flutter's `Colors.yellowAccent` shades.
    public static let yellowAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFFFF8D),
        shade200: Color(value: 0xFFFFFF00),
        shade400: Color(value: 0xFFFFEA00),
        shade700: Color(value: 0xFFFFD600),
    )
    /// Flutter's `Colors.amber` shades.
    public static let amber = MaterialSwatch(
        shade50: Color(value: 0xFFFFF8E1),
        shade100: Color(value: 0xFFFFECB3),
        shade200: Color(value: 0xFFFFE082),
        shade300: Color(value: 0xFFFFD54F),
        shade400: Color(value: 0xFFFFCA28),
        shade500: Color(value: 0xFFFFC107),
        shade600: Color(value: 0xFFFFB300),
        shade700: Color(value: 0xFFFFA000),
        shade800: Color(value: 0xFFFF8F00),
        shade900: Color(value: 0xFFFF6F00),
    )
    /// Flutter's `Colors.amberAccent` shades.
    public static let amberAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFFE57F),
        shade200: Color(value: 0xFFFFD740),
        shade400: Color(value: 0xFFFFC400),
        shade700: Color(value: 0xFFFFAB00),
    )
    /// Flutter's `Colors.orange` shades.
    public static let orange = MaterialSwatch(
        shade50: Color(value: 0xFFFFF3E0),
        shade100: Color(value: 0xFFFFE0B2),
        shade200: Color(value: 0xFFFFCC80),
        shade300: Color(value: 0xFFFFB74D),
        shade400: Color(value: 0xFFFFA726),
        shade500: Color(value: 0xFFFF9800),
        shade600: Color(value: 0xFFFB8C00),
        shade700: Color(value: 0xFFF57C00),
        shade800: Color(value: 0xFFEF6C00),
        shade900: Color(value: 0xFFE65100),
    )
    /// Flutter's `Colors.orangeAccent` shades.
    public static let orangeAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFFD180),
        shade200: Color(value: 0xFFFFAB40),
        shade400: Color(value: 0xFFFF9100),
        shade700: Color(value: 0xFFFF6D00),
    )
    /// Flutter's `Colors.deepOrange` shades.
    public static let deepOrange = MaterialSwatch(
        shade50: Color(value: 0xFFFBE9E7),
        shade100: Color(value: 0xFFFFCCBC),
        shade200: Color(value: 0xFFFFAB91),
        shade300: Color(value: 0xFFFF8A65),
        shade400: Color(value: 0xFFFF7043),
        shade500: Color(value: 0xFFFF5722),
        shade600: Color(value: 0xFFF4511E),
        shade700: Color(value: 0xFFE64A19),
        shade800: Color(value: 0xFFD84315),
        shade900: Color(value: 0xFFBF360C),
    )
    /// Flutter's `Colors.deepOrangeAccent` shades.
    public static let deepOrangeAccent = MaterialAccentSwatch(
        shade100: Color(value: 0xFFFF9E80),
        shade200: Color(value: 0xFFFF6E40),
        shade400: Color(value: 0xFFFF3D00),
        shade700: Color(value: 0xFFDD2C00),
    )
    /// Flutter's `Colors.brown` shades.
    public static let brown = MaterialSwatch(
        shade50: Color(value: 0xFFEFEBE9),
        shade100: Color(value: 0xFFD7CCC8),
        shade200: Color(value: 0xFFBCAAA4),
        shade300: Color(value: 0xFFA1887F),
        shade400: Color(value: 0xFF8D6E63),
        shade500: Color(value: 0xFF795548),
        shade600: Color(value: 0xFF6D4C41),
        shade700: Color(value: 0xFF5D4037),
        shade800: Color(value: 0xFF4E342E),
        shade900: Color(value: 0xFF3E2723),
    )
    /// Flutter's `Colors.grey` shades.
    public static let grey = MaterialSwatch(
        shade50: Color(value: 0xFFFAFAFA),
        shade100: Color(value: 0xFFF5F5F5),
        shade200: Color(value: 0xFFEEEEEE),
        shade300: Color(value: 0xFFE0E0E0),
        shade400: Color(value: 0xFFBDBDBD),
        shade500: Color(value: 0xFF9E9E9E),
        shade600: Color(value: 0xFF757575),
        shade700: Color(value: 0xFF616161),
        shade800: Color(value: 0xFF424242),
        shade900: Color(value: 0xFF212121),
    )
    /// Flutter's `Colors.blueGrey` shades.
    public static let blueGrey = MaterialSwatch(
        shade50: Color(value: 0xFFECEFF1),
        shade100: Color(value: 0xFFCFD8DC),
        shade200: Color(value: 0xFFB0BEC5),
        shade300: Color(value: 0xFF90A4AE),
        shade400: Color(value: 0xFF78909C),
        shade500: Color(value: 0xFF607D8B),
        shade600: Color(value: 0xFF546E7A),
        shade700: Color(value: 0xFF455A64),
        shade800: Color(value: 0xFF37474F),
        shade900: Color(value: 0xFF263238),
    )
}
