import Foundation

/// One line of `adiga doctor` output (E19-S2-T4).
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

    public init(name: String, level: Level, detail: String) {
        self.name = name
        self.level = level
        self.detail = detail
    }
}

/// The checks behind `adiga doctor`. Pure: the caller gathers the facts (the toolchain, the installed framework, the
/// folder), so the checks can be tested without a Swift toolchain.
public enum Doctor {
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
                detail: "not found on PATH. Install the Swift toolchain, then open a new terminal."))
        }
        if let framework {
            checks.append(DoctorCheck(
                name: "framework", level: .ok, detail: "Adiga \(framework.version) at \(framework.root)"))
        } else {
            checks.append(DoctorCheck(
                name: "framework", level: .warning,
                detail: "no installed framework. adiga create needs one: set ADIGA_HOME to the installed folder."))
        }
        if let runtimeHasICUData {
            if runtimeHasICUData {
                checks.append(DoctorCheck(name: "runtime", level: .ok, detail: "Skia runtime files found"))
            } else {
                checks.append(DoctorCheck(
                    name: "runtime", level: .warning,
                    detail: "no runtime folder with icudtl.dat beside the installed framework. adiga build cannot copy the Skia DLLs."))
            }
        }
        if hasPackage {
            checks.append(DoctorCheck(name: "package", level: .ok, detail: "Package.swift in this folder"))
        } else {
            checks.append(DoctorCheck(
                name: "package", level: .warning,
                detail: "no Package.swift in this folder. run, watch, build and test need an app folder."))
        }
        return checks
    }

    /// Whether any check failed, so the command exits with an error status.
    public static func hasFailure(_ checks: [DoctorCheck]) -> Bool {
        checks.contains { $0.level == .failure }
    }
}
