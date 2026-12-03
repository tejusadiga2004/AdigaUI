#if os(Linux)
import AdigaPlatform
import Foundation

/// Reads the desktop's appearance, text scale and locale for a Wayland app (E17-S1-T15). The settings come from GNOME's
/// `org.gnome.desktop.interface` schema through `gsettings`; the locale from the environment.
///
/// Parsing is kept apart from the reading, so it can be tested without a desktop.
public enum WaylandSystemInfo {
    /// Dark mode from `color-scheme` (`'prefer-dark'`, `'prefer-light'` or `'default'`).
    public static func isDarkMode(colorScheme output: String?) -> Bool {
        output?.contains("prefer-dark") ?? false
    }

    /// The text scale from `text-scaling-factor` (for example `1.0` or `1.25`). A missing or invalid value gives 1.
    public static func textScale(output: String?) -> Double {
        guard let output else { return 1 }
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(trimmed), value > 0 else { return 1 }
        return value
    }

    /// A BCP 47 locale from the environment (`LC_ALL`, then `LC_MESSAGES`, then `LANG`). `en_US.UTF-8` becomes `en-US`.
    /// `C` and `POSIX` (or nothing set) give `en-US`.
    public static func locale(environment: [String: String]) -> String {
        let raw = ["LC_ALL", "LC_MESSAGES", "LANG"]
            .compactMap { environment[$0] }
            .first { !$0.isEmpty } ?? "C"
        // Drop the encoding (".UTF-8") and any modifier ("@euro").
        let base = raw.split(whereSeparator: { $0 == "." || $0 == "@" }).first.map(String.init) ?? raw
        if base == "C" || base == "POSIX" || base.isEmpty {
            return "en-US"
        }
        return base.replacingOccurrences(of: "_", with: "-")
    }

    /// The system info for a window at `scale`. Settings that cannot be read fall back to the defaults: light mode, text
    /// scale 1, and the locale from the environment.
    public static func current(scale: Double, environment: [String: String] = ProcessInfo.processInfo.environment) -> SystemInfo {
        SystemInfo(
            devicePixelRatio: scale,
            isDarkMode: isDarkMode(colorScheme: gsetting("color-scheme")),
            locale: locale(environment: environment),
            textScaleFactor: textScale(output: gsetting("text-scaling-factor")))
    }

    /// Reads one key of `org.gnome.desktop.interface` with `gsettings`. Nil when `gsettings` is missing or fails.
    public static func gsetting(_ key: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["gsettings", "get", "org.gnome.desktop.interface", key]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
#endif
