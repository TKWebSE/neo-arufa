import UIKit
import UserNotifications
import WebKit

@main
final class App: UIResponder, UIApplicationDelegate, WKScriptMessageHandler, UNUserNotificationCenterDelegate {
    var window: UIWindow?
    let web = WKWebView()
    let center = UNUserNotificationCenter.current()
    let db = UserDefaults.standard
    var ready = false
    var pendingDay: String?

    var records: [String: Bool] = [:]
    var loadFailed = false
    var generation = 0
    var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("answers.json")
    }
    func readRecords() {
        do {
            if FileManager.default.fileExists(atPath: file.path) {
                records = try JSONDecoder().decode([String:Bool].self, from: Data(contentsOf: file))
            } else {
                records = db.dictionary(forKey: "log") as? [String:Bool] ?? [:]
            }
            loadFailed = false
        } catch { loadFailed = true }
    }
    var enabled: Bool { db.bool(forKey: "enabled") }
    var time: String { db.string(forKey: "time") ?? "22:00" }
    var calendar: Calendar { Calendar(identifier: .gregorian) }

    func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        readRecords()
        center.delegate = self
        let actions = [UNNotificationAction(identifier: "yes", title: "はい", options: []),
                       UNNotificationAction(identifier: "no", title: "いいえ", options: [])]
        center.setNotificationCategories([UNNotificationCategory(identifier: "daily", actions: actions, intentIdentifiers: [], options: [])])
        let controller = UIViewController()
        controller.view = web
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.configuration.userContentController.add(self, name: "neo")
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = controller
        window?.makeKeyAndVisible()
        let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web")!
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) { refresh() }
    func applicationSignificantTimeChange(_ application: UIApplication) { refresh() }

    func save(_ day: String, _ value: Bool?, notification: Bool = false) {
        if loadFailed { readRecords() }
        guard !loadFailed else { return }
        var log = records
        guard day <= key(Date()), !notification || log[day] == nil else { return }
        log[day] = value
        do {
            var dir = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var options = URLResourceValues()
            options.isExcludedFromBackup = true
            try dir.setResourceValues(options)
            try JSONEncoder().encode(log).write(to: file, options: [.atomic,.completeFileProtectionUntilFirstUserAuthentication])
            records = log
            db.removeObject(forKey: "log")
            center.removeDeliveredNotifications(withIdentifiers: [day,"monthly-" + String(Int(day.suffix(2)) ?? 0)])
        } catch { db.set(day, forKey: "retry") }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL == true,
              let m = message.body as? [String: Any], let op = m["op"] as? String else { return }
        switch op {
        case "load": ready = true
        case "answer":
            if let day = m["date"] as? String { save(day, m["value"] as? Bool) }
        case "system":
            UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
            return
        case "save":
            db.set(m["time"], forKey: "time")
            db.set(m["enabled"], forKey: "enabled")
            if enabled {
                center.requestAuthorization(options: [.alert,.sound]) { _,_ in
                    DispatchQueue.main.async { self.refresh(saved: true) }
                }
                return
            }
        default: return
        }
        refresh(saved: op == "save")
    }

    func refresh(saved: Bool = false, done: @escaping () -> Void = {}) {
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                let allowed = settings.authorizationStatus == .authorized
                if self.loadFailed { self.readRecords() }
                if self.loadFailed { done() } else { self.schedule(allowed, done) }
                guard self.ready else { return }
                var state: [String: Any] = ["time": self.time, "log": self.records, "enabled": self.enabled,
                    "setup": self.db.string(forKey: "time") != nil, "allowed": allowed, "saved": saved]
                state["open"] = self.pendingDay
                self.pendingDay = nil
                if self.db.bool(forKey: "failed") {
                    state["error"] = "通知を予約できませんでした。設定をご確認ください。"
                    self.db.removeObject(forKey: "failed")
                }
                if self.loadFailed {
                    state["error"] = "記録を読み込めません。端末のロック解除後に再度お試しください。"
                } else if let day = self.db.string(forKey: "retry") {
                    state["error"] = day + " の保存に失敗しました。再入力してください。"
                    if UIApplication.shared.applicationState == .active { self.db.removeObject(forKey: "retry") }
                }
                if let bytes = try? JSONSerialization.data(withJSONObject: state), let json = String(data: bytes, encoding: .utf8) {
                    self.web.evaluateJavaScript("window.receive(" + json + ")")
                }
            }
        }
    }

    func schedule(_ allowed: Bool, _ done: @escaping () -> Void) {
        generation += 1
        let version = generation
        let slots = enabled && allowed ? ReminderPlan.slots(now: Date(), time: time, log: records, calendar: calendar, key: key) : []
        if !enabled { center.removeAllDeliveredNotifications() }
        guard let url = Bundle.main.url(forResource: "notifications", withExtension: "json", subdirectory: "web"),
              let bytes = try? Data(contentsOf: url),
              let copy = try? JSONDecoder().decode([String:String].self, from: bytes) else {
            db.set(true, forKey: "failed")
            done()
            return
        }
        center.getPendingNotificationRequests { requests in
            DispatchQueue.main.async {
                guard version == self.generation else { done(); return }
                let old = Dictionary(uniqueKeysWithValues: requests.filter { $0.content.categoryIdentifier == "daily" }.map { ($0.identifier,$0) })
                let keep = Set(slots.map { $0.id })
                let stale = old.keys.filter { !keep.contains($0) }
                if !stale.isEmpty { self.center.removePendingNotificationRequests(withIdentifiers: stale) }
                let group = DispatchGroup()
                for slot in slots {
                    let content = UNMutableNotificationContent()
                    content.categoryIdentifier = "daily"
                    content.sound = .default
                    content.title = "NEO α"
                    content.body = copy["question"] ?? ""
                    if let n = slot.streak {
                        content.title += " ｜ 連続" + String(n) + "日"
                        content.body = (copy[String(n)] ?? copy["default"] ?? "") + "\n" + content.body
                    }
                    if let prior = old[slot.id], let trigger = prior.trigger as? UNCalendarNotificationTrigger,
                       trigger.dateComponents == slot.match, trigger.repeats == slot.repeats,
                       prior.content.title == content.title, prior.content.body == content.body { continue }
                    let trigger = UNCalendarNotificationTrigger(dateMatching: slot.match, repeats: slot.repeats)
                    group.enter()
                    self.center.add(UNNotificationRequest(identifier: slot.id, content: content, trigger: trigger)) { error in
                        if error != nil { UserDefaults.standard.set(true, forKey: "failed") }
                        group.leave()
                    }
                }
                group.notify(queue: .main, execute: done)
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
        completion([.banner,.sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completion: @escaping () -> Void) {
        DispatchQueue.main.async {
            let id = response.notification.request.identifier
            let day = id.hasPrefix("monthly-") ? self.key(response.notification.date) : id
            switch response.actionIdentifier {
            case "yes", "no": self.save(day, response.actionIdentifier == "yes", notification: true)
            case UNNotificationDefaultActionIdentifier: self.pendingDay = day
            default: break
            }
            self.refresh(done: completion)
        }
    }
}
