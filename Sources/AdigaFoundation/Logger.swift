#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif

public enum LogLevel: Int, Sendable, Comparable {
    case debug = 0
    case info = 1
    case warning = 2
    case error = 3

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct LogRecord: Hashable, Sendable {
    public let timestamp: Date
    public let level: LogLevel
    public let category: String
    public let message: String

    public init(timestamp: Date = Date(), level: LogLevel, category: String, message: String) {
        self.timestamp = timestamp
        self.level = level
        self.category = category
        self.message = message
    }
}

/// Logging facade. The sink decides where records go; the default prints one line per record
/// with an ISO-8601 timestamp from FoundationEssentials.
public struct Logger: Sendable {
    public let category: String
    public let minimumLevel: LogLevel
    public let sink: @Sendable (LogRecord) -> Void

    public init(
        category: String,
        minimumLevel: LogLevel = .info,
        sink: @escaping @Sendable (LogRecord) -> Void = { record in
            let stamp = record.timestamp.formatted(.iso8601)
            print("\(stamp) [\(record.level)] \(record.category): \(record.message)")
        }
    ) {
        self.category = category
        self.minimumLevel = minimumLevel
        self.sink = sink
    }

    public func log(_ level: LogLevel, _ message: @autoclosure () -> String) {
        guard level >= minimumLevel else { return }
        sink(LogRecord(level: level, category: category, message: message()))
    }
}
