import SwiftUI

// MARK: - Цвета

extension Color {
    init(hex: String, alpha: Double = 1) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(h, radix: 16) ?? 0
        self.init(.sRGB,
                  red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255,
                  opacity: alpha)
    }
}

func mixHex(_ a: String, _ b: String, _ t: Double) -> String {
    func rgb(_ s: String) -> [Double] {
        let v = UInt64(s.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        return [Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF)]
    }
    let A = rgb(a), B = rgb(b)
    let parts = (0..<3).map { i in Int((A[i] + (B[i] - A[i]) * t).rounded()) }
    return String(format: "#%02X%02X%02X", parts[0], parts[1], parts[2])
}

func rounded(_ size: CGFloat, _ weight: Font.Weight) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}

struct Look {
    let theme: ThemeID
    let colors: [String]

    var vivid: Bool { theme == .vivid }
    var accent: Color { vivid ? Color.white.opacity(0.85) : Color(hex: mixHex(colors[0], "#FFFFFF", 0.38)) }
    var strong: Color { vivid ? Color.white : accent }
    var ring: [Color] {
        vivid ? [Color.white.opacity(0.85), Color.white]
              : [Color(hex: mixHex(colors[0], "#FFFFFF", 0.12)), Color(hex: mixHex(colors[1], "#FFFFFF", 0.2))]
    }
    var cardFill: Color {
        switch theme {
        case .vivid: return Color.white.opacity(0.16)
        case .midnight: return Color.white.opacity(0.06)
        case .aurora: return Color.white.opacity(0.075)
        }
    }
    var cardStroke: Color {
        switch theme {
        case .vivid: return Color.white.opacity(0.24)
        case .midnight: return Color.white.opacity(0.09)
        case .aurora: return Color.white.opacity(0.12)
        }
    }
}

// MARK: - Фон: градиент + сияние + сезонные частицы

struct SchoolBackground: View {
    let look: Look
    let date: Date
    let festive: Bool

    var body: some View {
        ZStack {
            base
            Particles(date: date, festive: festive)
        }
    }

    @ViewBuilder private var base: some View {
        let c0 = Color(hex: look.colors[0])
        let c1 = Color(hex: look.colors[1])
        switch look.theme {
        case .vivid:
            ZStack {
                LinearGradient(colors: [c0, c1], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color.white.opacity(0.22), .clear], center: .topTrailing, startRadius: 0, endRadius: 240)
                RadialGradient(colors: [Color.black.opacity(0.18), .clear], center: .bottomLeading, startRadius: 0, endRadius: 260)
            }
        case .midnight:
            ZStack {
                Color.black
                RadialGradient(colors: [c0.opacity(0.24), .clear], center: UnitPoint(x: 0.1, y: -0.15), startRadius: 0, endRadius: 280)
                RadialGradient(colors: [c1.opacity(0.18), .clear], center: UnitPoint(x: 1, y: 1.15), startRadius: 0, endRadius: 240)
            }
        case .aurora:
            ZStack {
                LinearGradient(colors: [Color(hex: "#0A0B18"), Color(hex: "#121429")], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [c0.opacity(0.6), .clear], center: UnitPoint(x: 0.08, y: -0.12), startRadius: 0, endRadius: 300)
                RadialGradient(colors: [c1.opacity(0.5), .clear], center: UnitPoint(x: 1.02, y: 1.12), startRadius: 0, endRadius: 260)
            }
        }
    }
}

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

struct Particles: View {
    let date: Date
    let festive: Bool

    var body: some View {
        Canvas { ctx, size in
            let m = appCal.component(.month, from: date)
            // 0 снег, 1 лепестки, 2 искорки, 3 листья, 4 конфетти
            let kind: Int = festive ? 4 : (m == 12 || m <= 2) ? 0 : (m <= 5 ? 1 : (m <= 8 ? 2 : 3))
            var r = SeededRNG(seed: UInt64(stableHash(DayKey.of(date))) &+ UInt64(size.width))
            let area = Double(size.width * size.height)
            let count = Int(area / (kind == 0 ? 1100 : kind == 4 ? 1400 : 2200))
            let conf = ["#FF5C8A", "#FFD166", "#06D6A0", "#4CC9F0", "#B388FF", "#FF9F43"]
            let leaf = ["#FFB347", "#FF7F50", "#F2C14E"]
            for _ in 0..<min(count, 400) {
                let x = r.unit() * Double(size.width)
                let y = r.unit() * Double(size.height)
                switch kind {
                case 0:
                    let s = 1 + r.unit() * 2.6
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(0.12 + r.unit() * 0.4)))
                case 1:
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2 + r.unit() * 3, height: 1.5 + r.unit() * 2)),
                             with: .color(Color(hex: "#FFB3D1", alpha: 0.15 + r.unit() * 0.25)))
                case 2:
                    let s = 1 + r.unit() * 2
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)), with: .color(Color(hex: "#FFE58A", alpha: 0.12 + r.unit() * 0.3)))
                case 3:
                    let c = leaf[Int(r.unit() * Double(leaf.count)) % leaf.count]
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.5 + r.unit() * 2.5, height: 2 + r.unit() * 2)),
                             with: .color(Color(hex: c, alpha: 0.15 + r.unit() * 0.25)))
                default:
                    let c = conf[Int(r.unit() * Double(conf.count)) % conf.count]
                    let a = 2 + r.unit() * 3, b = 3 + r.unit() * 5
                    let rect = r.unit() > 0.5 ? CGRect(x: x, y: y, width: a, height: b) : CGRect(x: x, y: y, width: b, height: a)
                    ctx.fill(Path(rect), with: .color(Color(hex: c, alpha: 0.55 + r.unit() * 0.35)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Кольцо прогресса

struct RingView: View {
    let progress: Double
    let colors: [Color]
    let emoji: String
    let size: CGFloat

    var body: some View {
        let lw = max(4, size * 0.11)
        let p = min(1, max(0, progress))
        ZStack {
            Circle().fill(Color.white.opacity(0.07)).padding(lw)
            Circle().stroke(Color.white.opacity(0.16), lineWidth: lw)
            if p > 0.002 {
                Circle()
                    .trim(from: 0, to: p)
                    .stroke(AngularGradient(colors: colors, center: .center,
                                            startAngle: .degrees(0), endAngle: .degrees(max(1, 360 * p))),
                            style: StrokeStyle(lineWidth: lw, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            Text(emoji).font(.system(size: size * 0.4))
        }
        .padding(lw / 2)
        .frame(width: size, height: size)
    }
}

// MARK: - Стеклянная карточка

struct Glass: ViewModifier {
    let look: Look
    var radius: CGFloat = 14
    var pad: CGFloat = 10

    func body(content: Content) -> some View {
        content
            .padding(pad)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(look.cardFill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(look.cardStroke, lineWidth: 1))
    }
}

extension View {
    func glass(_ look: Look, radius: CGFloat = 14, pad: CGFloat = 10) -> some View {
        modifier(Glass(look: look, radius: radius, pad: pad))
    }

    func softShadow() -> some View {
        shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Строка урока

struct LessonRow: View {
    let p: Period
    let now: Date
    let big: Bool
    let otherDay: Bool
    let look: Look

    var body: some View {
        let cur = !otherDay && p.start <= now && now < p.end
        let past = !otherDay && now >= p.end
        let op: Double = past ? 0.42 : 1
        let fs: CGFloat = big ? 12.5 : 11
        let badge: CGFloat = big ? 18 : 15
        HStack(spacing: 7) {
            ZStack {
                Circle().fill(cur ? look.strong : Color.white.opacity(past ? 0.08 : 0.14))
                Text(past ? "✓" : "\(p.index)")
                    .font(rounded(fs - 3, .heavy))
                    .foregroundStyle(cur ? Color.black.opacity(0.78) : Color.white.opacity(op))
            }
            .frame(width: badge, height: badge)

            Text(big ? "\(hm(p.start))–\(hm(p.end))" : hm(p.start))
                .font(.system(size: fs - 1.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.white.opacity(op * 0.7))
                .lineLimit(1)

            Text((big ? iconFor(p.subject) + " " : "") + (p.subject.isEmpty ? "—" : p.subject))
                .font(rounded(fs, cur ? .heavy : .semibold))
                .foregroundStyle(Color.white.opacity(op))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 0)

            if big {
                Text(cur ? "сейчас" : "\(p.dur) мин")
                    .font(rounded(10, cur ? .heavy : .medium))
                    .foregroundStyle(cur ? look.strong : Color.white.opacity(op * 0.5))
            }
        }
        .padding(.vertical, 2)
        .padding(.leading, 3)
        .padding(.trailing, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(cur ? Color.white.opacity(look.vivid ? 0.24 : 0.12) : Color.clear))
    }
}

struct DayDots: View {
    let periods: [Period]
    let now: Date
    let look: Look

    var body: some View {
        HStack(spacing: 3) {
            ForEach(periods, id: \.self) { p in
                let cur = p.start <= now && now < p.end
                let past = now >= p.end
                Capsule()
                    .fill(cur ? look.strong : Color.white.opacity(past ? 0.75 : 0.22))
                    .frame(width: cur ? 14 : 6, height: 6)
            }
        }
    }
}

/// Живой обратный отсчёт, который iOS обновляет каждую секунду сама
struct TimerText: View {
    let to: Date
    let now: Date
    let size: CGFloat

    var body: some View {
        Text(timerInterval: min(now, to)...to, countsDown: true)
            .font(rounded(size, .heavy))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .multilineTextAlignment(.leading)
            .softShadow()
    }
}

/// Живые часы с секундами (таймер от полуночи = текущее время)
struct ClockText: View {
    let now: Date
    let size: CGFloat
    var opacity: Double = 0.65

    var body: some View {
        Text(appCal.startOfDay(for: now), style: .timer)
            .font(.system(size: size, weight: .semibold, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(Color.white.opacity(opacity))
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .frame(width: size * 5.4, alignment: .trailing)
    }
}

/// Полоска прогресса, которую iOS двигает сама (плавно, без обновления виджета)
struct LiveBar: View {
    let from: Date
    let to: Date
    let look: Look

    var body: some View {
        ProgressView(timerInterval: from...max(to, from.addingTimeInterval(1)), countsDown: false,
                     label: { EmptyView() }, currentValueLabel: { EmptyView() })
            .progressViewStyle(.linear)
            .tint(look.strong)
    }
}

struct BigCountdown: View {
    let ev: EventOcc
    let size: CGFloat
    let cap: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if ev.days == 0 {
                Text("Сегодня! \(ev.emoji)").font(rounded(size * 0.8, .heavy)).foregroundStyle(.white).softShadow()
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text("\(ev.name) 🎉").font(rounded(cap, .semibold)).foregroundStyle(Color.white.opacity(0.8)).lineLimit(1)
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 5) {
                    Text("\(ev.days)").font(rounded(size, .heavy)).foregroundStyle(.white).softShadow()
                    Text(daysWord(ev.days)).font(rounded(cap + 3, .bold)).foregroundStyle(Color.white.opacity(0.9))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Text("до: \(ev.emoji) \(ev.name)").font(rounded(cap, .semibold)).foregroundStyle(Color.white.opacity(0.8))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
    }
}
