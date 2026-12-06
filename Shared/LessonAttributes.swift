import Foundation
import ActivityKit

/// Данные для Live Activity (экран блокировки + Dynamic Island)
struct LessonAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var title: String
        var icon: String
        var label: String
        var next: String
        var caption: String
        var from: Date
        var to: Date
        var colorA: String
        var colorB: String
        var dayStart: Date
        var dayEnd: Date
        var theme: String
    }
}

extension LessonAttributes.ContentState {
    static func make(data: AppData, now: Date) -> LessonAttributes.ContentState? {
        let ps = data.periods(for: now)
        guard let first = ps.first, let last = ps.last else { return nil }
        guard now >= first.start.addingTimeInterval(-3600), now < last.end else { return nil }
        let info = computeInfo(periods: ps, now: now, data: data)
        guard let to = info.target, let from = info.from else { return nil }
        return LessonAttributes.ContentState(
            title: info.title, icon: info.icon, label: info.label, next: info.next, caption: info.caption,
            from: from, to: to, colorA: info.colors[0], colorB: info.colors[1],
            dayStart: first.start, dayEnd: last.end, theme: data.theme.rawValue)
    }
}
