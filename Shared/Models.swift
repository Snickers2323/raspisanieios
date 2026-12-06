import Foundation

// MARK: - Модель данных

struct Lesson: Codable, Hashable {
    var d: Int   // длительность урока, мин
    var b: Int   // перемена после урока, мин
}

struct LessonTemplate: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var lessons: [Lesson]
}

struct WeekDay: Codable, Hashable {
    var startMin: Int = 8 * 60 + 30
    var templateID: String
    var subjects: [String] = []
}

struct DayOverride: Codable, Hashable {
    var off: Bool = false
    var startMin: Int = 8 * 60 + 30
    var lessons: [Lesson] = []
    var subjects: [String] = []
}

struct CountdownEvent: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var emoji: String
    var month: Int
    var day: Int
    var year: Int? = nil   // nil — повторять каждый год
}

struct NotifySettings: Codable, Hashable {
    var on: Bool = true
    var before: [Int] = [3]
    var endSoon: Int = 0
    var bell: Bool = false
    var done: Bool = true
    var events: Bool = true
}

enum ThemeID: String, Codable, CaseIterable, Identifiable {
    case aurora, vivid, midnight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .aurora: return "🌌 Аврора"
        case .vivid: return "🍭 Сочная"
        case .midnight: return "🖤 Полночь"
        }
    }
}

struct AppData: Codable, Hashable {
    var templates: [LessonTemplate]
    var week: [WeekDay?]                       // 7 дней, 0 = понедельник
    var overrides: [String: DayOverride] = [:] // "yyyy-MM-dd" → изменения на день
    var events: [CountdownEvent]
    var notify: NotifySettings = NotifySettings()
    var theme: ThemeID = .aurora
    var liveAuto: Bool = true

    init(templates: [LessonTemplate], week: [WeekDay?], events: [CountdownEvent]) {
        self.templates = templates
        self.week = week
        self.events = events
    }

    static var `default`: AppData {
        let t45 = LessonTemplate(id: "t45", name: "45", lessons: [10, 10, 20, 20, 10, 0].map { Lesson(d: 45, b: $0) })
        let t40 = LessonTemplate(id: "t40", name: "40", lessons: [10, 10, 20, 20, 10, 0].map { Lesson(d: 40, b: $0) })
        let t35 = LessonTemplate(id: "t35", name: "35", lessons: [10, 10, 15, 15, 10, 0].map { Lesson(d: 35, b: $0) })
        let wd = WeekDay(startMin: 510, templateID: "t45", subjects: [])
        return AppData(
            templates: [t45, t40, t35],
            week: [wd, wd, wd, wd, wd, nil, nil],
            events: [
                CountdownEvent(name: "Новый год", emoji: "🎄", month: 1, day: 1),
                CountdownEvent(name: "Лето", emoji: "☀️", month: 6, day: 1),
                CountdownEvent(name: "1 сентября", emoji: "🎒", month: 9, day: 1),
            ]
        )
    }

    // Терпимое чтение: если в сохранённых данных нет какого-то поля — берём значение по умолчанию
    enum CodingKeys: String, CodingKey { case templates, week, overrides, events, notify, theme, liveAuto }

    init(from decoder: Decoder) throws {
        let def = AppData.default
        let c = try decoder.container(keyedBy: CodingKeys.self)
        templates = (try? c.decodeIfPresent([LessonTemplate].self, forKey: .templates)) ?? def.templates
        week = (try? c.decodeIfPresent([WeekDay?].self, forKey: .week)) ?? def.week
        overrides = (try? c.decodeIfPresent([String: DayOverride].self, forKey: .overrides)) ?? [:]
        events = (try? c.decodeIfPresent([CountdownEvent].self, forKey: .events)) ?? def.events
        notify = (try? c.decodeIfPresent(NotifySettings.self, forKey: .notify)) ?? NotifySettings()
        theme = (try? c.decodeIfPresent(ThemeID.self, forKey: .theme)) ?? .aurora
        liveAuto = (try? c.decodeIfPresent(Bool.self, forKey: .liveAuto)) ?? true
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(templates, forKey: .templates)
        try c.encode(week, forKey: .week)
        try c.encode(overrides, forKey: .overrides)
        try c.encode(events, forKey: .events)
        try c.encode(notify, forKey: .notify)
        try c.encode(theme, forKey: .theme)
        try c.encode(liveAuto, forKey: .liveAuto)
    }

    mutating func normalize() {
        if templates.isEmpty { templates = AppData.default.templates }
        while week.count < 7 { week.append(nil) }
        if week.count > 7 { week = Array(week.prefix(7)) }
        let firstID = templates[0].id
        for i in 0..<7 {
            if var w = week[i], template(w.templateID) == nil {
                w.templateID = firstID
                week[i] = w
            }
        }
    }

    func template(_ id: String) -> LessonTemplate? { templates.first { $0.id == id } }
}
