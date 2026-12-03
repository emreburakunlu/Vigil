import os

/// Shared logger for recoverable failures (persistence, notifications).
enum VigilLog {
    static let app = Logger(subsystem: "com.emreburakunlu.vigil", category: "app")
}
