import Foundation
var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
let format = DateFormatter()
format.locale = Locale(identifier: "en_US_POSIX")
format.timeZone = cal.timeZone
format.dateFormat = "yyyy-MM-dd"
func key(_ date: Date) -> String { format.string(from: date) }
for start in ["2026-12-31","2028-02-29","2027-02-01"] {
    for answered in [false,true] {
        for hour in [8,23] {
            let now = cal.date(byAdding: .hour, value: hour, to: format.date(from: start)!)!
            let slots = ReminderPlan.slots(now: now, time: "22:00", log: answered ? [start:true] : [:], calendar: cal, key: key)
            precondition(slots.count <= 62 && Set(slots.map { $0.id }).count == slots.count)
            precondition(slots.contains { $0.repeats })
            for i in 0...400 {
                let date = cal.date(byAdding: .day, value: i, to: now)!
                let parts = cal.dateComponents([.year,.month,.day], from: date)
                let fire = cal.date(bySettingHour: 22, minute: 0, second: 0, of: date)!
                let count = slots.filter {
                    fire > now && $0.match.hour == 22 && $0.match.minute == 0 && $0.match.day == parts.day && ($0.repeats || ($0.match.month == parts.month && $0.match.year == parts.year))
                }.count
                precondition(count == (i == 0 && (answered || hour > 22) ? 0 : 1), "start=\(start) hour=\(hour) answered=\(answered) day=\(i) count=\(count)")
            }
        }
    }
}
print("Reminder plan passed")
