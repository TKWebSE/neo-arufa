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

    var records: [String: Bool] { db.dictionary(forKey: "log") as? [String: Bool] ?? [:] }
    var enabled: Bool { db.bool(forKey: "enabled") }
    var time: String { db.string(forKey: "time") ?? "22:00" }
    var calendar: Calendar { Calendar(identifier: .gregorian) }

    func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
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
        var log = records
        guard day <= key(Date()), !notification || log[day] == nil else { return }
        log[day] = value
        db.set(log, forKey: "log")
        center.removeDeliveredNotifications(withIdentifiers: [day])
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
                self.schedule(allowed, done)
                guard self.ready else { return }
                var state: [String: Any] = ["time": self.time, "log": self.records, "enabled": self.enabled,
                    "setup": self.db.string(forKey: "time") != nil, "allowed": allowed, "saved": saved]
                state["open"] = self.pendingDay
                self.pendingDay = nil
                if self.db.bool(forKey: "failed") {
                    state["error"] = "通知を予約できませんでした。設定をご確認ください。"
                    self.db.removeObject(forKey: "failed")
                }
                if let bytes = try? JSONSerialization.data(withJSONObject: state), let json = String(data: bytes, encoding: .utf8) {
                    self.web.evaluateJavaScript("window.receive(" + json + ")")
                }
            }
        }
    }

    func schedule(_ allowed: Bool, _ done: @escaping () -> Void) {
        center.removeAllPendingNotificationRequests()
        guard enabled && allowed else {
            if !enabled { center.removeAllDeliveredNotifications() }
            done()
            return
        }
        let now = Date()
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { done(); return }
        let group = DispatchGroup()
        let log = records
        for offset in 0..<60 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: now),
                  let when = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: date),
                  when > now, log[key(when)] == nil else { continue }
            let content = UNMutableNotificationContent()
            content.categoryIdentifier = "daily"
            content.sound = .default
            content.title = "NEO α"
            content.body = "今日も己に勝ったか？"
            if offset == 0 || (offset == 1 && log[key(now)] != nil) {
                var n = 0
                while let prev = calendar.date(byAdding: .day, value: -n-1, to: when), log[key(prev)] == true { n += 1 }
                content.title += " ｜ 連続" + String(n) + "日"
                let lines = [29:"覚醒まで、あと一日。",90:"第二の覚醒まで、あと一日。",120:"限界を超えるまで、あと一日。",364:"伝説まで、あと一日。"]
                content.body = (lines[n] ?? "意志は、力になる。") + "\n" + content.body
            }
            var components = calendar.dateComponents([.year,.month,.day,.hour,.minute], from: when)
            components.calendar = calendar
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            group.enter()
            center.add(UNNotificationRequest(identifier: key(when), content: content, trigger: trigger)) { error in
                if error != nil { UserDefaults.standard.set(true, forKey: "failed") }
                group.leave()
            }
        }
        group.notify(queue: .main, execute: done)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
        completion([.banner,.sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completion: @escaping () -> Void) {
        DispatchQueue.main.async {
            let day = response.notification.request.identifier
            switch response.actionIdentifier {
            case "yes", "no": self.save(day, response.actionIdentifier == "yes", notification: true)
            case UNNotificationDefaultActionIdentifier: self.pendingDay = day
            default: break
            }
            self.refresh(done: completion)
        }
    }
}
