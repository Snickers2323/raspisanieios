import Foundation

// MARK: - Календарь и форматирование

let appCal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier: "ru_RU")
    c.timeZone = .current
    return c
}()

enum DayKey {
    static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func of(_ d: Date) -> String { fmt.string(from: d) }
}

private let hmFmt: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f
}()

func hm(_ d: Date) -> String { hmFmt.string(from: d) }

func hmFromMinutes(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }

let DAYS_FULL = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
let WD_UP = ["ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ", "ВС"]
let WD_CAP = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
let MONTHS_GEN = ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]
let MON_UP = ["ЯНВ", "ФЕВ", "МАР", "АПР", "МАЯ", "ИЮН", "ИЮЛ", "АВГ", "СЕН", "ОКТ", "НОЯ", "ДЕК"]

/// 0 = понедельник … 6 = воскресенье
func weekdayIndex(_ d: Date) -> Int { (appCal.component(.weekday, from: d) + 5) % 7 }

func fmtDate(_ d: Date) -> String {
    "\(appCal.component(.day, from: d)) \(MONTHS_GEN[appCal.component(.month, from: d) - 1])"
}

func dateShort(_ d: Date) -> String {
    "\(WD_UP[weekdayIndex(d)]) · \(appCal.component(.day, from: d)) \(MON_UP[appCal.component(.month, from: d) - 1])"
}

func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    let a = n % 10, b = n % 100
    if a == 1 && b != 11 { return one }
    if a >= 2 && a <= 4 && (b < 12 || b > 14) { return few }
    return many
}

func daysWord(_ n: Int) -> String { plural(n, "день", "дня", "дней") }

func fmtCountdown(_ seconds: Int) -> String {
    let s = max(0, seconds)
    let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
}

func stableHash(_ s: String) -> Int {
    var h: Int32 = 0
    for u in s.utf16 { h = h &* 31 &+ Int32(u) }
    return abs(Int(h))
}

enum Texts {
    static let done = ["Хорошего вечера! ✨", "Время отдохнуть 🎧", "Сегодня ты молодец 💪",
                       "Домашка сама себя не сделает 😉", "Можно выдохнуть 🌙", "Заслуженный отдых 🍿"]
    static let free = ["Можно выспаться 😴", "Время для себя 🎮", "Отдыхай как следует 🌿", "Отличный день для прогулки 🚶"]
}

enum Palette {
    static let lessons: [[String]] = [
        ["#6C63FF", "#B44CF0"], ["#2F80FF", "#2EC9F5"], ["#FF4D88", "#FF9548"], ["#12B89A", "#45D67A"],
        ["#9B51E0", "#F04FB8"], ["#FF9F43", "#FF5252"], ["#00B4F0", "#6A5CFF"], ["#E040FB", "#7C3AED"],
    ]
    static let rest = ["#14C994", "#1E88E5"]
    static let bigRest = ["#00C2D8", "#22C55E"]
    static let before = ["#FFA53A", "#FF4D6D"]
    static let done = ["#6D6AF7", "#3B3F9E"]
    static let free = ["#8B5CF6", "#3B82F6"]
    static let hot = ["#FF4D5E", "#FFA64C"]
}

func iconFor(_ s: String) -> String {
    let t = s.lowercased()
    let map: [(String, String)] = [
        ("физкульт", "🏃"), ("физ-ра", "🏃"), ("физра", "🏃"), ("алгебр", "📐"), ("геометр", "📐"),
        ("вероятн", "🎲"), ("статист", "🎲"), ("матем", "📐"), ("астроном", "🔭"), ("физик", "⚛️"),
        ("хим", "🧪"), ("биолог", "🌿"), ("истор", "🏛️"), ("обществ", "🏛️"), ("право", "⚖️"),
        ("эконом", "💰"), ("геогр", "🌍"), ("информ", "💻"), ("программ", "💻"), ("робот", "🤖"),
        ("музык", "🎵"), ("изо", "🎨"), ("рисов", "🎨"), ("мхк", "🎭"), ("черч", "📏"),
        ("англ", "🇬🇧"), ("немец", "🇩🇪"), ("франц", "🇫🇷"), ("испан", "🇪🇸"), ("китай", "🇨🇳"),
        ("русск", "✏️"), ("литер", "📚"), ("язык", "🔤"), ("технолог", "🔧"), ("труд", "🔧"),
        ("обж", "🛟"), ("оброн", "🛟"), ("проект", "🧠"), ("психол", "🧠"), ("шахмат", "♟️"),
        ("танц", "💃"), ("разговор", "🗣️"), ("классн", "🗣️"), ("кл. час", "🗣️"),
    ]
    for (k, e) in map where t.contains(k) { return e }
    return "📖"
}

// MARK: - Уроки

struct Period: Hashable {
    let index: Int
    let subject: String
    let start: Date
    let end: Date
    let brk: Int
    let dur: Int
    var name: String { subject.isEmpty ? "\(index) урок" : subject }
}

func paletteFor(_ p: Period) -> [String] {
    let n = Palette.lessons.count
    if p.subject.isEmpty { return Palette.lessons[(p.index - 1) % n] }
    return Palette.lessons[stableHash(p.subject.lowercased().trimmingCharacters(in: .whitespaces)) % n]
}

struct ResolvedDay {
    var startMin: Int
    var lessons: [Lesson]
    var subjects: [String]
}

struct EventOcc: Hashable {
    let name: String
    let emoji: String
    let date: Date
    let days: Int
}

func eventLine(_ e: EventOcc) -> String {
    if e.days == 0 { return "\(e.emoji) Сегодня: \(e.name)!" }
    if e.days == 1 { return "\(e.emoji) \(e.name) уже завтра!" }
    return "\(e.emoji) \(e.name) через \(e.days) \(daysWord(e.days))"
}

extension AppData {
    func resolved(for day: Date) -> ResolvedDay? {
        if let o = overrides[DayKey.of(day)] {
            if o.off || o.lessons.isEmpty { return nil }
            return ResolvedDay(startMin: o.startMin, lessons: o.lessons, subjects: o.subjects)
        }
        guard let w = week[weekdayIndex(day)], let t = template(w.templateID), !t.lessons.isEmpty else { return nil }
        return ResolvedDay(startMin: w.startMin, lessons: t.lessons, subjects: w.subjects)
    }

    func periods(for day: Date) -> [Period] {
        guard let r = resolved(for: day) else { return [] }
        var cursor = appCal.startOfDay(for: day).addingTimeInterval(TimeInterval(r.startMin * 60))
        var out: [Period] = []
        for (i, l) in r.lessons.enumerated() {
            let s = cursor
            let e = s.addingTimeInterval(TimeInterval(l.d * 60))
            let brk = i == r.lessons.count - 1 ? 0 : l.b
            cursor = e.addingTimeInterval(TimeInterval(brk * 60))
            out.append(Period(index: i + 1, subject: i < r.subjects.count ? r.subjects[i] : "",
                              start: s, end: e, brk: brk, dur: l.d))
        }
        return out
    }

    func nextSchoolDay(after now: Date) -> (k: Int, date: Date, periods: [Period])? {
        let today = appCal.startOfDay(for: now)
        for k in 1...14 {
            guard let d = appCal.date(byAdding: .day, value: k, to: today) else { continue }
            let p = periods(for: d)
            if !p.isEmpty { return (k, d, p) }
        }
        return nil
    }

    func upcomingEvents(_ now: Date) -> [EventOcc] {
        let today = appCal.startOfDay(for: now)
        let y = appCal.component(.year, from: now)
        var out: [EventOcc] = []
        for e in events {
            func mk(_ year: Int) -> Date? { appCal.date(from: DateComponents(year: year, month: e.month, day: e.day)) }
            var d: Date?
            if let fy = e.year {
                d = mk(fy)
                if let dd = d, dd < today { d = nil }
            } else {
                d = mk(y)
                if let dd = d, dd < today { d = mk(y + 1) }
            }
            guard let date = d else { continue }
            let days = appCal.dateComponents([.day], from: today, to: appCal.startOfDay(for: date)).day ?? 0
            out.append(EventOcc(name: e.name, emoji: e.emoji.isEmpty ? "🎉" : e.emoji, date: date, days: days))
        }
        return out.sorted { $0.days < $1.days }
    }

    func weekStats() -> (count: Int, minutes: Int) {
        var c = 0, m = 0
        for w in week {
            guard let w = w, let t = template(w.templateID) else { continue }
            c += t.lessons.count
            m += t.lessons.reduce(0) { $0 + $1.d }
        }
        return (c, m)
    }

    func summary(for w: WeekDay?) -> String {
        guard let w = w, let t = template(w.templateID), !t.lessons.isEmpty else { return "выходной" }
        var mins = w.startMin
        for (i, l) in t.lessons.enumerated() { mins += l.d + (i < t.lessons.count - 1 ? l.b : 0) }
        return "\(t.lessons.count) ур., \(hmFromMinutes(w.startMin))–\(hmFromMinutes(mins))"
    }
}

// MARK: - Что происходит сейчас

enum Phase: String { case free, before, lesson, brk, done }

struct NowInfo {
    var phase: Phase
    var label: String
    var labelShort: String
    var title: String
    var icon: String
    var short: String
    var colors: [String]
    var caption: String = ""
    var next: String = ""
    var sub: String = ""
    var target: Date? = nil
    var from: Date? = nil
    var cur: Int? = nil
    var untilSchool: Date? = nil
    var untilCaption: String = ""
    var festive: Bool = false
    var event: EventOcc? = nil

    func frac(_ now: Date) -> Double {
        switch phase {
        case .done: return 1
        case .free: return 0
        default: break
        }
        guard let f = from, let t = target, t > f else { return 0 }
        return min(1, max(0, now.timeIntervalSince(f) / t.timeIntervalSince(f)))
    }
}

func computeInfo(periods: [Period], now: Date, data: AppData) -> NowInfo {
    let nx = data.nextSchoolDay(after: now)
    let ev = data.upcomingEvents(now).first
    let dayIdx = appCal.component(.day, from: now)

    var nextDayLine = ""
    var untilCaption = ""
    if let nx = nx, let f = nx.periods.first {
        let w = nx.k == 1 ? "Завтра" : WD_CAP[weekdayIndex(nx.date)]
        nextDayLine = "\(w) \(hm(f.start))" + (f.subject.isEmpty ? "" : " · \(iconFor(f.subject)) \(f.subject)")
        untilCaption = "до уроков · \(WD_CAP[weekdayIndex(nx.date)].lowercased()) \(hm(f.start))"
    }
    let untilSchool = nx?.periods.first?.start

    guard let first = periods.first, let last = periods.last else {
        var i = NowInfo(phase: .free, label: "СЕГОДНЯ ВЫХОДНОЙ", labelShort: "ВЫХОДНОЙ", title: "Отдыхаем",
                        icon: "🛋️", short: "выходной", colors: Palette.free)
        i.sub = Texts.free[dayIdx % Texts.free.count]
        i.next = nextDayLine
        i.untilSchool = untilSchool
        i.untilCaption = untilCaption
        i.event = ev
        i.festive = ev?.days == 0
        return i
    }

    let count = periods.count
    let countWord = plural(count, "УРОК", "УРОКА", "УРОКОВ")

    if now < first.start {
        var i = NowInfo(phase: .before, label: "СКОРО УРОКИ · \(count) \(countWord)", labelShort: "СКОРО",
                        title: first.name, icon: iconFor(first.subject), short: "скоро", colors: Palette.before)
        i.caption = "до начала · \(hm(first.start))"
        i.next = "Первый: \(first.name) · \(hm(first.start))"
        i.target = first.start
        i.from = first.start.addingTimeInterval(-3600)
        i.event = ev
        i.festive = ev?.days == 0
        return i
    }

    if now >= last.end {
        let fri = weekdayIndex(now) == 4 || nx == nil || (nx?.k ?? 0) > 1
        var i = NowInfo(phase: .done, label: fri ? "УРОКИ ВСЁ · ВПЕРЕДИ ВЫХОДНЫЕ" : "УРОКИ ЗАКОНЧИЛИСЬ",
                        labelShort: "СВОБОДА", title: fri ? "Выходные!" : "Свобода!", icon: fri ? "🥳" : "🎉",
                        short: "всё!", colors: Palette.done)
        i.sub = Texts.done[dayIdx % Texts.done.count]
        i.next = nextDayLine
        i.untilSchool = untilSchool
        i.untilCaption = untilCaption
        i.event = ev
        i.festive = fri || ev?.days == 0
        return i
    }

    for (k, p) in periods.enumerated() {
        let n: Period? = k + 1 < count ? periods[k + 1] : nil
        if now >= p.start && now < p.end {
            let hot = p.end.timeIntervalSince(now) <= 300
            let lbl = hot ? "ЕЩЁ ЧУТЬ-ЧУТЬ" : (n == nil ? "ПОСЛЕДНИЙ УРОК" : "СЕЙЧАС")
            var i = NowInfo(phase: .lesson, label: "\(lbl) · \(p.index) ИЗ \(count)", labelShort: "\(p.index) УРОК",
                            title: p.name, icon: hot ? "🔥" : iconFor(p.subject), short: "\(p.index) урок",
                            colors: hot ? Palette.hot : paletteFor(p))
            i.caption = "до звонка · \(hm(p.end))"
            i.next = n.map { "→ \($0.name) · \(hm($0.start))" } ?? "→ Потом домой 🏁"
            i.target = p.end
            i.from = p.start
            i.cur = p.index
            i.event = ev
            i.festive = ev?.days == 0
            return i
        }
        if let n = n, now >= p.end && now < n.start {
            let big = n.start.timeIntervalSince(p.end) >= 15 * 60
            var i = NowInfo(phase: .brk, label: (big ? "БОЛЬШАЯ ПЕРЕМЕНА" : "ПЕРЕМЕНА") + " · ДАЛЬШЕ \(n.index)",
                            labelShort: "ПЕРЕМЕНА", title: big ? "Перекус" : "Перемена", icon: big ? "🥪" : "🚶",
                            short: "перемена", colors: big ? Palette.bigRest : Palette.rest)
            i.caption = "до урока · \(hm(n.start))"
            i.next = "→ \(iconFor(n.subject)) \(n.name) · \(hm(n.start))"
            i.target = n.start
            i.from = p.end
            i.event = ev
            i.festive = ev?.days == 0
            return i
        }
    }

    var i = NowInfo(phase: .done, label: "УРОКИ ЗАКОНЧИЛИСЬ", labelShort: "СВОБОДА", title: "Свобода!",
                    icon: "🎉", short: "всё!", colors: Palette.done)
    i.next = nextDayLine
    i.event = ev
    return i
}

// Какой список уроков показывать: сегодняшний или следующего учебного дня
struct LessonList {
    let list: [Period]
    let other: Bool
    let head: String
}

func listFor(info: NowInfo, periods: [Period], now: Date, data: AppData) -> LessonList {
    if info.phase == .free || info.phase == .done {
        guard let n = data.nextSchoolDay(after: now) else {
            return LessonList(list: [], other: true, head: "УРОКОВ НЕ ЗАПЛАНИРОВАНО")
        }
        let word = n.k == 1 ? "ЗАВТРА" : n.k == 2 ? "ПОСЛЕЗАВТРА" : DAYS_FULL[weekdayIndex(n.date)].uppercased()
        let head = word + (n.k <= 2 ? " · \(WD_UP[weekdayIndex(n.date)])" : "") +
            " · \(n.periods.count) \(plural(n.periods.count, "УРОК", "УРОКА", "УРОКОВ"))"
        return LessonList(list: n.periods, other: true, head: head)
    }
    return LessonList(list: periods, other: false,
                      head: "СЕГОДНЯ · \(periods.count) \(plural(periods.count, "УРОК", "УРОКА", "УРОКОВ"))")
}

func windowOf(_ list: [Period], now: Date, max: Int, other: Bool) -> [Period] {
    if list.count <= max { return list }
    if other { return Array(list.prefix(max)) }
    var i = list.firstIndex { $0.end > now } ?? (list.count - max)
    i = Swift.max(0, Swift.min(i - 1, list.count - max))
    return Array(list[i..<(i + max)])
}

// MARK: - Моменты, когда виджет должен измениться

enum TimelinePlan {
    static func boundaries(from now: Date, data: AppData, horizon: TimeInterval) -> [Date] {
        let end = now.addingTimeInterval(horizon)
        let today = appCal.startOfDay(for: now)
        var all: [Date] = []
        for k in 0...2 {
            guard let day = appCal.date(byAdding: .day, value: k, to: today) else { continue }
            if k > 0 { all.append(day.addingTimeInterval(1)) }
            for p in data.periods(for: day) {
                all.append(p.start.addingTimeInterval(-3600))
                all.append(p.start)
                all.append(p.end.addingTimeInterval(-300))
                all.append(p.end)
            }
        }
        return Array(Set(all.filter { $0 > now && $0 <= end })).sorted()
    }

    /// Точки для ленты виджета: каждый звонок + каждую минуту, пока идут уроки (чтобы кольцо двигалось)
    static func dates(from now: Date, data: AppData) -> [Date] {
        let horizon: TimeInterval = 4 * 3600
        var set = Set<Date>([now])
        boundaries(from: now, data: data, horizon: horizon).forEach { set.insert($0) }

        var windows: [ClosedRange<Date>] = []
        let today = appCal.startOfDay(for: now)
        for k in 0...1 {
            guard let day = appCal.date(byAdding: .day, value: k, to: today) else { continue }
            let ps = data.periods(for: day)
            if let f = ps.first, let l = ps.last {
                windows.append(f.start.addingTimeInterval(-3600)...l.end)
            }
        }
        var t = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.up) * 60)
        let end = now.addingTimeInterval(horizon)
        while t <= end {
            if windows.contains(where: { $0.contains(t) }) { set.insert(t) }
            t = t.addingTimeInterval(60)
        }
        return Array(set.sorted().prefix(300))
    }
}
