import Foundation
import SwiftUI
import UserNotifications
import ActivityKit
import BackgroundTasks

// MARK: - Состояние приложения

@MainActor
final class AppModel: ObservableObject {
    @Published var data: AppData {
        didSet {
            if data != oldValue {
                Store.save(data)
                scheduleSync()
            }
        }
    }

    private var syncTask: Task<Void, Never>?

    init() {
        data = Store.load()
    }

    func reload() {
        let d = Store.load()
        if d != data { data = d }
    }

    func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            if Task.isCancelled { return }
            await self?.syncAll()
        }
    }

    func syncAll() async {
        await Notifier.sync(data: data)
        await LiveManager.sync(data: data, allowStart: data.liveAuto)
    }
}

// MARK: - Уведомления

struct PlannedNote {
    let id: String
    let date: Date
    let title: String
    let body: String
}

enum Notifier {
    static func requestAuth() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func mins(_ n: Int) -> String { "\(n) \(plural(n, "минуту", "минуты", "минут"))" }

    /// Уведомления на ближайшие 7 дней (у iOS лимит 64, берём 60)
    static func plan(_ data: AppData, now: Date) -> [PlannedNote] {
        let N = data.notify
        var out: [PlannedNote] = []
        func add(_ date: Date, _ type: String, _ title: String, _ body: String) {
            guard date > now else { return }
            out.append(PlannedNote(id: "rasp|\(Int(date.timeIntervalSince1970))|\(type)|\(stableHash(title + body))",
                                   date: date, title: title, body: body))
        }
        let today = appCal.startOfDay(for: now)
        for k in 0..<7 {
            guard let day = appCal.date(byAdding: .day, value: k, to: today) else { continue }
            let ps = data.periods(for: day)
            for (i, p) in ps.enumerated() {
                let n: Period? = i + 1 < ps.count ? ps[i + 1] : nil
                for m in N.before {
                    let body = i == 0 ? "Первый урок · \(hm(p.start)). Пора собираться! 🎒"
                                      : "\(p.index) урок · \(hm(p.start))–\(hm(p.end))"
                    add(p.start.addingTimeInterval(TimeInterval(-m * 60)), "b\(m)",
                        "\(iconFor(p.subject)) \(p.name) через \(mins(m))", body)
                }
                if N.endSoon > 0 {
                    add(p.end.addingTimeInterval(TimeInterval(-N.endSoon * 60)), "e",
                        "⏳ До конца урока \(mins(N.endSoon))",
                        p.name + (n.map { " · дальше \($0.name)" } ?? " · это последний урок 🏁"))
                }
                if N.bell, let n = n {
                    add(p.end, "bell", (p.brk >= 15 ? "🥪 Большая перемена · " : "🔔 Перемена · ") + "\(p.brk) мин",
                        "Дальше: \(iconFor(n.subject)) \(n.name) в \(hm(n.start))")
                }
                if N.done && n == nil {
                    add(p.end, "done", "🎉 Уроки закончились!", Texts.done[appCal.component(.day, from: p.end) % Texts.done.count])
                }
            }
        }
        if N.events {
            for ev in data.upcomingEvents(now) where ev.days <= 1 {
                if let d0 = appCal.date(bySettingHour: 9, minute: 0, second: 0, of: ev.date) {
                    add(d0, "ev", "\(ev.emoji) Сегодня: \(ev.name)!", "Отличного дня! 🎉")
                }
                if ev.days == 1, let d1 = appCal.date(bySettingHour: 19, minute: 0, second: 0, of: now) {
                    add(d1, "ev1", "\(ev.emoji) Завтра: \(ev.name)", "Осталось совсем чуть-чуть ✨")
                }
            }
        }
        return Array(out.sorted { $0.date < $1.date }.prefix(60))
    }

    static func sync(data: AppData) async {
        let c = UNUserNotificationCenter.current()
        let pending = await c.pendingNotificationRequests()
        let ours = pending.map { $0.identifier }.filter { $0.hasPrefix("rasp|") }
        let items = data.notify.on ? plan(data, now: Date()) : []
        let want = Set(items.map { $0.id })
        let stale = ours.filter { !want.contains($0) }
        if !stale.isEmpty { c.removePendingNotificationRequests(withIdentifiers: stale) }
        let have = Set(ours)
        for x in items where !have.contains(x.id) {
            let content = UNMutableNotificationContent()
            content.title = x.title
            content.body = x.body
            content.sound = .default
            content.threadIdentifier = "raspisanie"
            let comps = appCal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: x.date)
            let req = UNNotificationRequest(identifier: x.id, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await c.add(req)
        }
    }

    static func test() async {
        _ = await requestAuth()
        let content = UNMutableNotificationContent()
        content.title = "📐 Алгебра через 3 минуты"
        content.body = "Вот так будут выглядеть уведомления 👋"
        content.sound = .default
        let req = UNNotificationRequest(identifier: "test-\(UUID().uuidString)", content: content,
                                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
        try? await UNUserNotificationCenter.current().add(req)
    }
}

// Показывать уведомления, даже когда приложение открыто
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}

// MARK: - Live Activity

@MainActor
enum LiveManager {
    static var enabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }
    static var running: Bool { !Activity<LessonAttributes>.activities.isEmpty }

    /// Возвращает false, если сейчас нечего показывать (нет уроков)
    @discardableResult
    static func sync(data: AppData, allowStart: Bool) async -> Bool {
        let acts = Activity<LessonAttributes>.activities
        guard let st = LessonAttributes.ContentState.make(data: data, now: Date()) else {
            for a in acts { await a.end(nil, dismissalPolicy: .immediate) }
            return false
        }
        let content = ActivityContent(state: st, staleDate: st.to, relevanceScore: 100)
        if let a = acts.first {
            await a.update(content)
            for extra in acts.dropFirst() { await extra.end(nil, dismissalPolicy: .immediate) }
        } else if allowStart && enabled {
            _ = try? Activity.request(attributes: LessonAttributes(), content: content, pushType: nil)
        }
        return true
    }

    static func stop() async {
        for a in Activity<LessonAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
}

// MARK: - Фоновое обновление (iOS запускает его примерно к звонку — когда сочтёт нужным)

enum BGRefresh {
    static let id = "ru.raspisanie.app.refresh"

    static func schedule(data: AppData) {
        let now = Date()
        let next = TimelinePlan.boundaries(from: now, data: data, horizon: 36 * 3600).first ?? now.addingTimeInterval(3600)
        let req = BGAppRefreshTaskRequest(identifier: id)
        req.earliestBeginDate = next
        try? BGTaskScheduler.shared.submit(req)
    }

    static func handle() async {
        let data = Store.load()
        await LiveManager.sync(data: data, allowStart: false)
        await Notifier.sync(data: data)
        schedule(data: data)
    }
}

// MARK: - Импорт из Scriptable

enum ScriptableImport {
    static func parseHM(_ s: String) -> Int? {
        let parts = s.split(whereSeparator: { ":.-".contains($0) }).compactMap { Int($0) }
        guard parts.count == 2, parts[0] < 24, parts[1] < 60 else { return nil }
        return parts[0] * 60 + parts[1]
    }

    static func apply(_ text: String, to base: AppData) -> AppData? {
        guard let raw = text.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any] else { return nil }
        var out = base

        if let tpls = obj["templates"] as? [String: Any] {
            var list: [LessonTemplate] = []
            for (name, v) in tpls.sorted(by: { $0.key < $1.key }) {
                guard let t = v as? [String: Any], let ds = t["d"] as? [Int], !ds.isEmpty else { continue }
                let bs = t["b"] as? [Int] ?? []
                let lessons = ds.enumerated().map { (i, d) in Lesson(d: d, b: i < bs.count ? bs[i] : 10) }
                list.append(LessonTemplate(id: "s_\(name)", name: name, lessons: lessons))
            }
            if !list.isEmpty { out.templates = list }
        }

        if let week = obj["week"] as? [String: Any] {
            for n in 1...7 {
                let v = week[String(n)]
                if let c = v as? [String: Any] {
                    let tname = c["template"] as? String ?? ""
                    let tid = out.templates.first { $0.name == tname }?.id ?? out.templates[0].id
                    let start = parseHM(c["start"] as? String ?? "08:30") ?? 510
                    out.week[n - 1] = WeekDay(startMin: start, templateID: tid, subjects: c["subjects"] as? [String] ?? [])
                } else if v is NSNull {
                    out.week[n - 1] = nil
                }
            }
        }

        if let evs = obj["events"] as? [[String: Any]] {
            var list: [CountdownEvent] = []
            for e in evs {
                guard let name = e["name"] as? String, let date = e["date"] as? String else { continue }
                let p = date.split(separator: "-").compactMap { Int($0) }
                let emoji = e["emoji"] as? String ?? "🎉"
                if p.count == 2 { list.append(CountdownEvent(name: name, emoji: emoji, month: p[0], day: p[1])) }
                if p.count == 3 { list.append(CountdownEvent(name: name, emoji: emoji, month: p[1], day: p[2], year: p[0])) }
            }
            out.events = list
        }

        if let n = obj["notify"] as? [String: Any] {
            if let v = n["on"] as? Bool { out.notify.on = v }
            if let v = n["before"] as? [Int] { out.notify.before = v }
            if let v = n["endSoon"] as? Int { out.notify.endSoon = v }
            if let v = n["bell"] as? Bool { out.notify.bell = v }
            if let v = n["done"] as? Bool { out.notify.done = v }
            if let v = n["events"] as? Bool { out.notify.events = v }
        }
        if let t = obj["theme"] as? String, let th = ThemeID(rawValue: t) { out.theme = th }
        out.overrides = [:]
        out.normalize()
        return out
    }
}
