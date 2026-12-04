import Foundation

/// One line of `adiga doctor` output (E19-S2-T4). `fix` is the command the developer runs to resolve it, when there is one.
public struct DoctorCheck: Equatable, Sendable {
    public enum Level: Equatable, Sendable {
        case ok
        /// Something a command needs is missing, but the other commands still work.
        case warning
        /// A required tool is missing. `adiga doctor` exits with status 1.
        case failure
    }

    public let name: String
    public let level: Level
    public let detail: String
    public let fix: String?

    public init(name: String, level: Level, detail: String, fix: String? = nil) {
        self.name = name
        self.level = level
        self.detail = detail
        self.fix = fix
    }
}

/// A development package the Linux build needs, found by its pkg-config module (the names `Package.swift` uses).
public struct LinuxDependency: Equatable, Sendable {
    public let module: String
    public let aptPackage: String

    public static let all: [LinuxDependency] = [
        LinuxDependency(module: "wayland-client", aptPackage: "libwayland-dev"),
        LinuxDependency(module: "wayland-cursor", aptPackage: "libwayland-dev"),
        LinuxDependency(module: "xkbcommon", aptPackage: "libxkbcommon-dev"),
        LinuxDependency(module: "libdecor-0", aptPackage: "libdecor-0-dev"),
        LinuxDependency(module: "fontconfig", aptPackage: "libfontconfig-dev"),
        LinuxDependency(module: "freetype2", aptPackage: "libfreetype-dev"),
        LinuxDependency(module: "gio-2.0", aptPackage: "libglib2.0-dev"),
    ]
}

/// The checks behind `adiga doctor`. Pure: the caller gathers the facts (the toolchain, the installed framework, the
/// folder), so the checks can be tested without a Swift toolchain.
public enum Doctor {
    /// The fix for a missing installed framework: point ADIGA_HOME at the installed folder, in the platform's shell.
    public static var setAdigaHomeCommand: String {
        #if os(Windows)
        "setx ADIGA_HOME \"%USERPROFILE%\\.adiga\""
        #else
        "export ADIGA_HOME=\"$HOME/.adiga\""
        #endif
    }

    /// The fix for a bundle that is not installed yet, or whose runtime files are missing: run the platform's installer
    /// from the unzipped bundle folder.
    public static var runInstallerCommand: String {
        #if os(Windows)
        "powershell -ExecutionPolicy Bypass -File install.ps1   (from the unzipped bundle folder)"
        #else
        "sh install.sh   (from the unzipped bundle folder)"
        #endif
    }

    /// The checks for these facts. `swiftVersion` is nil when swift was not found. `runtimeHasICUData` is nil on
    /// platforms that need no runtime files.
    public static func checks(
        swiftVersion: String?,
        framework: PrebuiltFramework?,
        runtimeHasICUData: Bool?,
        hasPackage: Bool
    ) -> [DoctorCheck] {
        var checks: [DoctorCheck] = []
        if let swiftVersion {
            checks.append(DoctorCheck(name: "swift", level: .ok, detail: swiftVersion))
        } else {
            checks.append(DoctorCheck(
                name: "swift", level: .failure,
                detail: "not found on PATH. Install the Swift toolchain, then open a new terminal.",
                fix: "install the Swift 6.4.x toolchain from https://www.swift.org/install/, then open a new terminal"))
        }
        if let framework {
            checks.append(DoctorCheck(
                name: "framework", level: .ok, detail: "Adiga \(framework.version) at \(framework.root)"))
        } else {
            checks.append(DoctorCheck(
                name: "framework", level: .warning,
                detail: "no installed framework. adiga create needs one: set ADIGA_HOME to the installed folder.",
                fix: setAdigaHomeCommand))
        }
        if let runtimeHasICUData {
            if runtimeHasICUData {
                checks.append(DoctorCheck(name: "runtime", level: .ok, detail: "Skia runtime files found"))
            } else {
                checks.append(DoctorCheck(
                    name: "runtime", level: .warning,
                    detail: "no runtime folder with icudtl.dat beside the installed framework. adiga build cannot copy the Skia DLLs.",
                    fix: runInstallerCommand))
            }
        }
        if hasPackage {
            checks.append(DoctorCheck(name: "package", level: .ok, detail: "Package.swift in this folder"))
        } else {
            checks.append(DoctorCheck(
                name: "package", level: .warning,
                detail: "no Package.swift in this folder. run, watch, build and test need an app folder.",
                fix: "adiga create MyApp   (creates a new app folder; or cd into your app folder)"))
        }
        return checks
    }

    /// The Linux checks (E19-S2-T6): pkg-config, and the development packages the Linux build finds with it. A missing
    /// package is a warning, as in `flutter doctor`: the command prints the `apt` line and does not run it.
    public static func linuxChecks(pkgConfigFound: Bool, isPresent: (LinuxDependency) -> Bool) -> [DoctorCheck] {
        guard pkgConfigFound else {
            return [DoctorCheck(
                name: "pkg-config", level: .failure,
                detail: "not found on PATH. The Linux build finds its libraries with it.",
                fix: "sudo apt install pkg-config")]
        }
        let missing = LinuxDependency.all.filter { !isPresent($0) }
        if missing.isEmpty {
            return [DoctorCheck(name: "packages", level: .ok, detail: "Linux development packages found")]
        }
        let packages = Array(Set(missing.map(\.aptPackage))).sorted().joined(separator: " ")
        return [DoctorCheck(
            name: "packages", level: .warning,
            detail: "missing development packages. Building apps needs them.",
            fix: "sudo apt install \(packages)")]
    }

    /// Whether any check failed, so the command exits with an error status.
    public static func hasFailure(_ checks: [DoctorCheck]) -> Bool {
        checks.contains { $0.level == .failure }
    }
}
