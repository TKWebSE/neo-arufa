import Foundation

struct ReminderPlan {
    struct Slot {
        let id: String
        let match: DateComponents
        let repeats: Bool
        let streak: Int?
    }

    static func slots(now: Date, time: String, log: [String:Bool], calendar cal: Calendar,
                      key: (Date) -> String) -> [Slot] {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, let today = cal.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: now)
        else { return [] }
        let answered = log[key(now)] != nil
        let first = today > now && !answered ? 0 : 1
        var overrides = Set<Int>()
        if answered && today > now { overrides.insert(cal.component(.day, from: now)) }
        let dynamic = first == 0 || answered
        if dynamic, let next = cal.date(byAdding: .day, value: first, to: now) {
            overrides.insert(cal.component(.day, from: next))
        }
        var slots = [Slot]()
        // Most reminders recur indefinitely. Reserve dated slots only for
        // the early-answer exception and the next personalized reminder.
        for d in 1...31 where !overrides.contains(d) {
            var match = DateComponents()
            match.calendar = cal
            match.day = d
            match.hour = parts[0]
            match.minute = parts[1]
            slots.append(Slot(id: "monthly-\(d)", match: match, repeats: true, streak: nil))
        }
        if overrides.isEmpty { return slots }
        for i in first...1500 {
            guard slots.count < 62, let day = cal.date(byAdding: .day, value: i, to: now) else { break }
            guard overrides.contains(cal.component(.day, from: day)), log[key(day)] == nil else { continue }
            var match = cal.dateComponents([.year,.month,.day], from: day)
            match.calendar = cal
            match.hour = parts[0]
            match.minute = parts[1]
            var streak: Int?
            if i == first && dynamic {
                var n = 0
                while let prev = cal.date(byAdding: .day, value: -n-1, to: day), log[key(prev)] == true { n += 1 }
                streak = n
            }
            slots.append(Slot(id: key(day), match: match, repeats: false, streak: streak))
        }
        return slots
    }
}
