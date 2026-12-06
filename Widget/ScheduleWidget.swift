import WidgetKit
import SwiftUI

@main
struct RaspisanieWidgets: WidgetBundle {
    var body: some Widget {
        ScheduleWidget()
        LessonLiveActivity()
    }
}

// MARK: - Лента виджета

struct SEntry: TimelineEntry {
    let date: Date
    let data: AppData
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SEntry { SEntry(date: Date(), data: .default) }

    func getSnapshot(in context: Context, completion: @escaping (SEntry) -> Void) {
        completion(SEntry(date: Date(), data: Store.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SEntry>) -> Void) {
        let data = Store.load()
        let now = Date()
        // Заранее отдаём iOS готовые состояния на каждый звонок и каждую минуту уроков —
        // поэтому виджет меняется ровно по звонку, без задержек и без лишних обновлений.
        let dates = TimelinePlan.dates(from: now, data: data)
        let entries = dates.map { SEntry(date: $0, data: data) }
        let last = dates.last ?? now
        let reload = last > now ? last : now.addingTimeInterval(1800)
        completion(Timeline(entries: entries, policy: .after(reload)))
    }
}

struct ScheduleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScheduleWidget", provider: Provider()) { entry in
            WidgetRoot(entry: entry)
        }
        .configurationDisplayName("Расписание")
        .description("Текущий урок, таймер до звонка, расписание и отсчёты.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct WidgetRoot: View {
    let entry: SEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let now = entry.date
        let data = entry.data
        let periods = data.periods(for: now)
        let info = computeInfo(periods: periods, now: now, data: data)
        let look = Look(theme: data.theme, colors: info.colors)
        let accessory = family == .accessoryCircular || family == .accessoryRectangular || family == .accessoryInline

        content(now: now, data: data, periods: periods, info: info, look: look)
            .containerBackground(for: .widget) {
                if accessory {
                    Color.clear
                } else {
                    SchoolBackground(look: look, date: now, festive: info.festive)
                }
            }
    }

    @ViewBuilder
    private func content(now: Date, data: AppData, periods: [Period], info: NowInfo, look: Look) -> some View {
        switch family {
        case .systemSmall:
            SmallView(info: info, now: now, look: look).padding(13)
        case .systemLarge:
            LargeView(info: info, now: now, look: look, periods: periods, data: data).padding(14)
        case .accessoryCircular:
            CircularView(info: info, now: now)
        case .accessoryRectangular:
            RectView(info: info, now: now)
        case .accessoryInline:
            Text("\(info.icon) \(info.title)" + (info.target.map { " · до \(hm($0))" } ?? ""))
        default:
            MediumView(info: info, now: now, look: look, periods: periods, data: data).padding(13)
        }
    }
}

// MARK: - Общие куски

struct HeroTop: View {
    let info: NowInfo
    let now: Date
    let look: Look
    let ring: CGFloat
    let label: CGFloat
    let title: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            RingView(progress: info.frac(now), colors: look.ring, emoji: info.icon, size: ring)
            VStack(alignment: .leading, spacing: 1) {
                Text(info.labelShort)
                    .font(rounded(label, .heavy))
                    .foregroundStyle(look.accent)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(info.title)
                    .font(rounded(title, .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .softShadow()
            }
        }
    }
}

struct HeroBottom: View {
    let info: NowInfo
    let now: Date
    let timer: CGFloat
    let caption: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let t = info.target {
                TimerText(to: t, now: now, size: timer)
                Text(info.caption).font(rounded(caption, .medium)).foregroundStyle(Color.white.opacity(0.7)).lineLimit(1)
            } else if let ev = info.event {
                BigCountdown(ev: ev, size: timer, cap: caption)
            } else if let u = info.untilSchool {
                TimerText(to: u, now: now, size: timer)
                Text(info.untilCaption).font(rounded(caption, .medium)).foregroundStyle(Color.white.opacity(0.7)).lineLimit(1)
            } else if !info.sub.isEmpty {
                Text(info.sub).font(rounded(caption + 2, .semibold)).foregroundStyle(Color.white.opacity(0.9))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }
}

// MARK: - Маленький

struct SmallView: View {
    let info: NowInfo
    let now: Date
    let look: Look

    var body: some View {
        let foot = info.target != nil ? info.next : (info.next.isEmpty ? info.sub : info.next)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(dateShort(now)).font(rounded(9.5, .heavy)).foregroundStyle(Color.white.opacity(0.6)).lineLimit(1)
                Spacer(minLength: 0)
                ClockText(now: now, size: 9.5, opacity: 0.6)
            }
            Spacer().frame(height: 8)
            HeroTop(info: info, now: now, look: look, ring: 40, label: 8.5, title: 15)
            Spacer(minLength: 2)
            HeroBottom(info: info, now: now, timer: 28, caption: 9.5)
            Spacer().frame(height: 5)
            if !foot.isEmpty {
                Text(foot).font(rounded(9.5, .semibold)).foregroundStyle(Color.white.opacity(0.85))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Средний

struct MediumView: View {
    let info: NowInfo
    let now: Date
    let look: Look
    let periods: [Period]
    let data: AppData

    var body: some View {
        let L = listFor(info: info, periods: periods, now: now, data: data)
        let showEvent = info.event != nil && (info.phase == .lesson || info.phase == .brk || info.phase == .before)
        let shown = windowOf(L.list, now: now, max: 4, other: L.other)

        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                HeroTop(info: info, now: now, look: look, ring: 42, label: 8.5, title: 16)
                Spacer(minLength: 2)
                HeroBottom(info: info, now: now, timer: 30, caption: 9.5)
                Spacer().frame(height: 6)
                if let f = info.from, let t = info.target, info.phase != .before {
                    LiveBar(from: f, to: t, look: look)
                } else if !info.next.isEmpty {
                    Text(info.next).font(rounded(9.5, .semibold)).foregroundStyle(Color.white.opacity(0.85))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .frame(width: 138, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .topLeading)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(dateShort(now)).font(rounded(9, .heavy)).foregroundStyle(look.accent).lineLimit(1)
                    Spacer(minLength: 0)
                    ClockText(now: now, size: 9)
                }
                Spacer().frame(height: 4)
                if L.other {
                    Text(L.head).font(rounded(8.5, .bold)).foregroundStyle(Color.white.opacity(0.6)).lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer().frame(height: 2)
                }
                if shown.isEmpty {
                    Text("Пока без уроков 🌴").font(rounded(11, .semibold)).foregroundStyle(Color.white.opacity(0.85))
                }
                ForEach(shown, id: \.self) { p in
                    LessonRow(p: p, now: now, big: false, otherDay: L.other, look: look)
                }
                Spacer(minLength: 0)
                if showEvent, let ev = info.event {
                    Text(eventLine(ev)).font(rounded(9.5, .bold)).foregroundStyle(Color.white.opacity(0.9))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glass(look, radius: 16, pad: 9)
        }
    }
}

// MARK: - Большой

struct Tile<V: View>: View {
    let look: Look
    let label: String
    let value: V

    init(look: Look, label: String, @ViewBuilder value: () -> V) {
        self.look = look
        self.label = label
        self.value = value()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(rounded(8.5, .heavy)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 2)
            value
        }
        .frame(maxWidth: .infinity, minHeight: 30, maxHeight: 30, alignment: .leading)
        .glass(look, radius: 12, pad: 8)
    }
}

struct LargeView: View {
    let info: NowInfo
    let now: Date
    let look: Look
    let periods: [Period]
    let data: AppData

    var body: some View {
        let L = listFor(info: info, periods: periods, now: now, data: data)
        let shown = windowOf(L.list, now: now, max: 5, other: L.other)
        let total = periods.count
        let doneCount = periods.filter { $0.end <= now }.count
        let ws = data.weekStats()

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(DAYS_FULL[weekdayIndex(now)]), \(fmtDate(now))")
                    .font(rounded(13, .heavy)).foregroundStyle(Color.white.opacity(0.95)).lineLimit(1)
                Spacer(minLength: 0)
                ClockText(now: now, size: 12, opacity: 0.7)
            }
            Spacer().frame(height: 9)

            // главная карточка
            HStack(spacing: 12) {
                RingView(progress: info.frac(now), colors: look.ring, emoji: info.icon, size: 64)
                VStack(alignment: .leading, spacing: 0) {
                    Text(info.label).font(rounded(9, .heavy)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.6)
                    Text(info.title).font(rounded(19, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6).softShadow()
                    Spacer().frame(height: 2)
                    if let t = info.target {
                        TimerText(to: t, now: now, size: 27)
                        Text(info.caption).font(rounded(10, .medium)).foregroundStyle(Color.white.opacity(0.7))
                        if let f = info.from, info.phase != .before {
                            LiveBar(from: f, to: t, look: look).padding(.top, 4)
                        }
                    } else if let u = info.untilSchool {
                        TimerText(to: u, now: now, size: 27)
                        Text(info.untilCaption).font(rounded(10, .medium)).foregroundStyle(Color.white.opacity(0.7))
                    } else if !info.sub.isEmpty {
                        Text(info.sub).font(rounded(13, .semibold)).foregroundStyle(Color.white.opacity(0.9))
                    }
                }
                Spacer(minLength: 0)
            }
            .glass(look, radius: 18, pad: 11)
            Spacer().frame(height: 8)

            // плитки
            HStack(spacing: 8) {
                Tile(look: look, label: "📚 УРОКИ") {
                    Text(info.phase == .free ? "нет" : info.phase == .done ? "\(total) ✓" :
                            info.phase == .before ? "\(total)" : "\(info.cur ?? doneCount) / \(total)")
                        .font(rounded(16, .heavy)).foregroundStyle(.white).lineLimit(1)
                }
                if total > 0 && info.phase != .done, let lastEnd = periods.last?.end {
                    Tile(look: look, label: "🏁 ДО ДОМА") { TimerText(to: lastEnd, now: now, size: 15) }
                } else {
                    Tile(look: look, label: "🗓 ЗА НЕДЕЛЮ") {
                        Text("\(ws.count) ур. · \(ws.minutes / 60) ч").font(rounded(14, .heavy)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                if let ev = info.event {
                    Tile(look: look, label: "\(ev.emoji) \(ev.name.uppercased())") {
                        Text(ev.days == 0 ? "сегодня!" : "\(ev.days) \(daysWord(ev.days))")
                            .font(rounded(15, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    }
                } else {
                    Tile(look: look, label: "✨ НАСТРОЕНИЕ") {
                        Text(info.sub.isEmpty ? "Ты справишься!" : info.sub).font(rounded(11, .bold))
                            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
            }
            Spacer().frame(height: 8)

            // список
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(L.head).font(rounded(9, .heavy)).foregroundStyle(look.accent).lineLimit(1)
                    Spacer(minLength: 0)
                    if !L.other { DayDots(periods: periods, now: now, look: look) }
                }
                Spacer().frame(height: 4)
                if shown.isEmpty {
                    Text("Уроков пока нет 🌴").font(rounded(12, .semibold)).foregroundStyle(Color.white.opacity(0.85))
                }
                ForEach(shown, id: \.self) { p in
                    LessonRow(p: p, now: now, big: true, otherDay: L.other, look: look)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(look, radius: 16, pad: 9)

            Spacer(minLength: 0)
        }
    }
}

// MARK: - Экран блокировки

struct CircularView: View {
    let info: NowInfo
    let now: Date

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let f = info.from, let t = info.target {
                ProgressView(timerInterval: f...max(t, f.addingTimeInterval(1)), countsDown: false,
                             label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .progressViewStyle(.circular)
                    .padding(2)
            }
            VStack(spacing: 0) {
                Text(info.icon).font(.system(size: 12))
                if let t = info.target {
                    Text(timerInterval: min(now, t)...t, countsDown: true)
                        .font(rounded(11, .bold)).monospacedDigit()
                        .multilineTextAlignment(.center).lineLimit(1).minimumScaleFactor(0.5)
                        .frame(maxWidth: 40)
                } else if let ev = info.event {
                    Text("\(ev.days)").font(rounded(15, .heavy))
                    Text("дн.").font(rounded(8, .medium))
                } else {
                    Text(info.short).font(rounded(8, .medium)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
    }
}

struct RectView: View {
    let info: NowInfo
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(info.icon) \(info.title)").font(rounded(14, .bold)).lineLimit(1).minimumScaleFactor(0.7)
            if let t = info.target {
                Text(timerInterval: min(now, t)...t, countsDown: true)
                    .font(rounded(22, .heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            } else if let ev = info.event {
                Text(eventLine(ev)).font(rounded(12, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            if !info.next.isEmpty {
                Text(info.next).font(rounded(11, .medium)).opacity(0.8).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
