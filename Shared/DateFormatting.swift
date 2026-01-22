import Foundation

/// Date formatting utilities used across iOS and watchOS.
enum DateFormatting {

    /// Relative formatter for "Last synced..." displays.
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    /// Short date/time formatter.
    private static let shortFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    /// Medium date formatter (date only).
    private static let mediumDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    /// Time only formatter.
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()

    /// Returns a relative time string like "5 min ago" or "2 hr ago".
    static func relativeString(from date: Date) -> String {
        relativeFormatter.localizedString(for: date, relativeTo: Date())
    }

    /// Returns a short date/time string.
    static func shortString(from date: Date) -> String {
        shortFormatter.string(from: date)
    }

    /// Returns a medium date string (date only).
    static func mediumDateString(from date: Date) -> String {
        mediumDateFormatter.string(from: date)
    }

    /// Returns a time-only string.
    static func timeString(from date: Date) -> String {
        timeFormatter.string(from: date)
    }

    /// Returns a "Last synced" display string.
    /// - Parameter date: The last sync date, or nil if never synced.
    /// - Returns: A formatted string like "Last synced: 5 min ago" or "Never synced".
    static func lastSyncedString(from date: Date?) -> String {
        guard let date = date else {
            return "Never synced"
        }

        let now = Date()
        let interval = now.timeIntervalSince(date)

        if interval < 60 {
            return "Last synced: just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "Last synced: \(minutes) min ago"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "Last synced: \(hours) hr ago"
        } else {
            return "Last synced: \(mediumDateString(from: date))"
        }
    }
}
