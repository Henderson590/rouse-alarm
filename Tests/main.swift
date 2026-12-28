import Foundation

var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "America/Chicago")!
func date(_ d: Int, _ h: Int, _ m: Int, month: Int = 1) -> Date {
    cal.date(from: DateComponents(year: 2027, month: month, day: d, hour: h, minute: m))!
}
func check(_ ok: Bool, _ name: String) {
    if !ok { print("FAIL: \(name)"); exit(1) }
    print("ok: \(name)")
}

// 2027-01-04 is a Monday.
var weekly = WakeAlarm(hour: 7, minute: 0, weekdays: [2, 3], since: date(3, 12, 0))
let rings = AlarmPlan.rings(weekly, now: date(3, 13, 0), dismissed: [], calendar: cal)
check(rings.count == 18, "3 mornings x 6 rings")
check(rings[0].fire == date(4, 7, 0), "first ring Monday 7:00")
check(rings[5].fire == date(4, 7, 15), "last backup 7:15")
check(rings[12].fire == date(11, 7, 0), "third morning is next Monday")

check(AlarmPlan.active([weekly], now: date(4, 6, 59), dismissed: [], calendar: cal) == nil, "not active early")
let live = AlarmPlan.active([weekly], now: date(4, 7, 20), dismissed: [], calendar: cal)
check(live?.occurrence == date(4, 7, 0), "active after ringing")
let after = AlarmPlan.rings(weekly, now: date(4, 7, 5), dismissed: [live!.key], calendar: cal)
check(after.first?.fire == date(5, 7, 0), "solving removes today only")

weekly.since = date(4, 7, 5)
check(AlarmPlan.active([weekly], now: date(4, 7, 6), dismissed: [], calendar: cal) == nil,
      "saving after the time does not trigger the puzzle")

let once = WakeAlarm(hour: 6, minute: 30, since: date(4, 22, 0))
let single = AlarmPlan.rings(once, now: date(4, 22, 1), dismissed: [], calendar: cal)
check(single.count == 6 && single[0].fire == date(5, 6, 30), "one-time alarm rings tomorrow")
check(AlarmPlan.rings(once, now: date(5, 9, 0), dismissed: [], calendar: cal).isEmpty, "one-time alarm ends")

let dst = WakeAlarm(hour: 7, minute: 0, weekdays: [1], since: date(13, 12, 0, month: 3))
check(AlarmPlan.rings(dst, now: date(13, 12, 0, month: 3), dismissed: [], calendar: cal)[0].fire
      == date(14, 7, 0, month: 3), "daylight saving morning still 7:00")
print("All plan tests passed")
