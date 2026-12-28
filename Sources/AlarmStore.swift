import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI

struct RouseMetadata: AlarmMetadata {}

/// The "I'm up" button on the ringing alarm: opens the app, which shows the puzzle.
struct OpenRouseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "I'm up"
    static var openAppWhenRun = true
    func perform() async throws -> some IntentResult { .result() }
}

/// What we have actually handed to iOS.
struct Booked: Codable {
    var id: UUID
    var alarmID: UUID
    var key: String        // which morning; empty for the repeating first ring
    var signature: String  // time and repeat days, to spot changes
    var fire: Date?
}

@MainActor
final class AlarmStore: ObservableObject {
    @Published var alarms: [WakeAlarm] = [] { didSet { save(alarms, "alarms") } }
    @Published var active: Ring?
    @Published var problem: String?

    private var booked: [Booked] = [] { didSet { save(booked, "booked") } }
    private var dismissed: Set<String> = [] { didSet { save(dismissed, "dismissed") } }
    private var syncing = false
    private var again = false

    init() {
        alarms = load("alarms") ?? []
        booked = load("booked") ?? []
        dismissed = load("dismissed") ?? []
    }

    func upsert(_ alarm: WakeAlarm) {
        var a = alarm
        a.since = Date()
        if let i = alarms.firstIndex(where: { $0.id == a.id }) { alarms[i] = a } else { alarms.append(a) }
        alarms.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        Task { await sync() }
    }

    func delete(_ offsets: IndexSet) {
        alarms.remove(atOffsets: offsets)
        Task { await sync() }
    }

    func testAlarm() {
        let t = Calendar.current.dateComponents([.hour, .minute], from: Date() + 120)
        upsert(WakeAlarm(hour: t.hour!, minute: t.minute!, rings: 3, gapMinutes: 2))
    }

    func solved() {
        guard let ring = active else { return }
        dismissed.insert(ring.key)
        // Silence the repeating first ring if it is still sounding. It stays booked for next week.
        let sounding = Set((try? AlarmManager.shared.alarms)?.filter { $0.state == .alerting }.map(\.id) ?? [])
        for b in booked where b.alarmID == ring.alarmID && b.key.isEmpty && sounding.contains(b.id) {
            try? AlarmManager.shared.stop(id: b.id)
        }
        active = nil
        Task { await sync() }
    }

    func refresh() {
        active = AlarmPlan.active(alarms, now: Date(), dismissed: dismissed, calendar: .current)
    }

    /// Make what iOS has booked match what the user asked for. Safe to call any time.
    func sync() async {
        if syncing { again = true; return }
        syncing = true
        repeat { again = false; await reconcile() } while again
        syncing = false
    }

    private func reconcile() async {
        refresh()
        do {
            var state = AlarmManager.shared.authorizationState
            if state == .notDetermined { state = try await AlarmManager.shared.requestAuthorization() }
            guard state == .authorized else {
                problem = "Alarms are NOT set. Allow alarms for Rouse in Settings, then reopen the app."
                return
            }
        } catch {
            problem = "Alarms are NOT set: \(error.localizedDescription)"
            return
        }

        let now = Date()
        var wanted: [(booked: Booked, schedule: Alarm.Schedule)] = []

        for a in alarms where a.enabled {
            let rings = AlarmPlan.rings(a, now: now, dismissed: dismissed, calendar: .current)
            // Repeating alarms: the first ring repeats weekly in iOS, so it never runs out.
            if !a.weekdays.isEmpty {
                let sig = "\(a.hour):\(a.minute):\(a.weekdays.sorted())"
                let time = Alarm.Schedule.Relative.Time(hour: a.hour, minute: a.minute)
                let days = a.weekdays.sorted().map(Self.weekday)
                wanted.append((Booked(id: UUID(), alarmID: a.id, key: "", signature: sig, fire: nil),
                               .relative(.init(time: time, repeats: .weekly(days)))))
            }
            for r in rings where r.fire > now && (a.weekdays.isEmpty || r.index > 0) {
                let sig = "\(r.index)@\(Int(r.fire.timeIntervalSince1970))"
                wanted.append((Booked(id: UUID(), alarmID: a.id, key: r.key, signature: sig, fire: r.fire),
                               .fixed(r.fire)))
            }
        }

        func same(_ x: Booked, _ y: Booked) -> Bool {
            x.alarmID == y.alarmID && x.key == y.key && x.signature == y.signature
        }

        // Cancel what is no longer wanted. A ring already sounding stays until its morning is solved.
        let onSystem = Set((try? AlarmManager.shared.alarms)?.map(\.id) ?? [])
        var keep: [Booked] = []
        for b in booked {
            let stillWanted = wanted.contains { same($0.booked, b) }
            let sounding = (b.fire.map { $0 <= now } ?? false) && !dismissed.contains(b.key)
                && alarms.contains { $0.id == b.alarmID && $0.enabled }
            if (stillWanted || sounding) && onSystem.contains(b.id) {
                keep.append(b)
            } else {
                try? AlarmManager.shared.stop(id: b.id)
                try? AlarmManager.shared.cancel(id: b.id)
            }
        }
        booked = keep

        var failed: String?
        for item in wanted where !booked.contains(where: { same($0, item.booked) }) {
            do {
                try await schedule(item.booked.id, item.schedule)
                booked.append(item.booked)
            } catch {
                failed = error.localizedDescription
            }
        }
        problem = failed.map { "Some alarms could NOT be set: \($0)" }

        // Switch off one-time alarms that are finished.
        for i in alarms.indices where alarms[i].enabled && alarms[i].weekdays.isEmpty {
            if AlarmPlan.rings(alarms[i], now: now, dismissed: dismissed, calendar: .current).isEmpty {
                alarms[i].enabled = false
            }
        }
    }

    private func schedule(_ id: UUID, _ when: Alarm.Schedule) async throws {
        let button = AlarmButton(text: "I'm up", textColor: .white, systemImageName: "sun.max.fill")
        let alert = AlarmPresentation.Alert(title: "WAKE UP",
                                            secondaryButton: button,
                                            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<RouseMetadata>(presentation: AlarmPresentation(alert: alert),
                                                       tintColor: .orange)
        let config = AlarmManager.AlarmConfiguration.alarm(schedule: when,
                                                           attributes: attributes,
                                                           secondaryIntent: OpenRouseIntent(),
                                                           sound: .named("rouse.wav"))
        _ = try await AlarmManager.shared.schedule(id: id, configuration: config)
    }

    private static func weekday(_ n: Int) -> Locale.Weekday {
        [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday][n - 1]
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private func load<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}
