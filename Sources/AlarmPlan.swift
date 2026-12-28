import Foundation

/// One alarm the user set up. Pure data: no AlarmKit here, so it can be tested on its own.
struct WakeAlarm: Codable, Identifiable, Equatable {
    var id = UUID()
    var hour = 7
    var minute = 0
    var weekdays: Set<Int> = []      // Calendar numbering, 1 = Sunday. Empty = ring once.
    var enabled = true
    var rings = 6                    // the first ring plus backups
    var gapMinutes = 3
    var since = Date()               // last saved; earlier times are ignored
}

struct Ring: Equatable {
    var alarmID: UUID
    var occurrence: Date             // when the first ring of this morning happens
    var index: Int                   // 0 = first ring
    var fire: Date
    var key: String { "\(alarmID.uuidString)|\(Int(occurrence.timeIntervalSince1970))" }
}

enum AlarmPlan {
    /// How long after the last backup the puzzle is still required.
    static let grace: TimeInterval = 15 * 60

    static func window(_ a: WakeAlarm) -> TimeInterval {
        Double((a.rings - 1) * a.gapMinutes * 60) + grace
    }

    static func occurrences(_ a: WakeAlarm, after start: Date, count: Int, calendar: Calendar) -> [Date] {
        var time = DateComponents(hour: a.hour, minute: a.minute, second: 0)
        var found: [Date] = []
        let from = max(start, a.since)
        if a.weekdays.isEmpty {
            // A one-time alarm is the first matching time after it was saved.
            if let d = calendar.nextDate(after: a.since, matching: time, matchingPolicy: .nextTime), d > start {
                found.append(d)
            }
            return found
        }
        for day in a.weekdays {
            time.weekday = day
            var cursor = from
            for _ in 0..<count {
                guard let d = calendar.nextDate(after: cursor, matching: time, matchingPolicy: .nextTime) else { break }
                found.append(d)
                cursor = d
            }
        }
        return Array(found.sorted().prefix(count))
    }

    /// Every ring for the next few mornings, including one that is in progress right now.
    static func rings(_ a: WakeAlarm, now: Date, dismissed: Set<String>, calendar: Calendar) -> [Ring] {
        guard a.enabled else { return [] }
        return occurrences(a, after: now - window(a), count: 3, calendar: calendar)
            .flatMap { start in
                (0..<a.rings).map { i in
                    Ring(alarmID: a.id, occurrence: start, index: i,
                         fire: start + Double(i * a.gapMinutes * 60))
                }
            }
            .filter { !dismissed.contains($0.key) }
    }

    /// The morning that still needs the puzzle solved, if any.
    static func active(_ alarms: [WakeAlarm], now: Date, dismissed: Set<String>, calendar: Calendar) -> Ring? {
        alarms.flatMap { rings($0, now: now, dismissed: dismissed, calendar: calendar) }
            .filter { $0.index == 0 && $0.fire <= now }
            .first
    }
}
