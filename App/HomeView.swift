import SwiftUI

// MARK: - Главный экран: всё обновляется каждую секунду

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSettings = false
    @State private var liveMessage: String?
    @State private var liveRunning = LiveManager.running

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date
            let data = model.data
            let periods = data.periods(for: now)
            let info = computeInfo(periods: periods, now: now, data: data)
            let look = Look(theme: data.theme, colors: info.colors)

            ZStack {
                SchoolBackground(look: look, date: now, festive: info.festive)
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.8), value: info.colors)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        header(now: now, look: look)
                        HeroCard(info: info, now: now, look: look)
                        tiles(info: info, now: now, look: look, periods: periods, data: data)
                        eventsStrip(data: data, now: now, look: look)
                        lessonsCard(info: info, now: now, look: look, periods: periods, data: data)
                        liveCard(look: look)
                        Text(Store.linked ? "✅ Виджет подключён" : "⚠️ Виджет не видит данные приложения — смотри инструкцию")
                            .font(rounded(11, .medium))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(model)
        }
        .alert("Dynamic Island", isPresented: Binding(get: { liveMessage != nil }, set: { if !$0 { liveMessage = nil } })) {
            Button("Ок", role: .cancel) {}
        } message: {
            Text(liveMessage ?? "")
        }
    }

    // MARK: шапка

    private func header(now: Date, look: Look) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DAYS_FULL[weekdayIndex(now)])
                    .font(rounded(30, .heavy))
                    .foregroundStyle(.white)
                Text("\(fmtDate(now)) · \(timeString(now))")
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(look.accent)
                    .contentTransition(.numericText())
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(look.cardFill))
                    .overlay(Circle().stroke(look.cardStroke, lineWidth: 1))
            }
        }
        .padding(.top, 8)
    }

    private func timeString(_ d: Date) -> String {
        let c = appCal.dateComponents([.hour, .minute, .second], from: d)
        return String(format: "%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    // MARK: плитки

    private func tiles(info: NowInfo, now: Date, look: Look, periods: [Period], data: AppData) -> some View {
        let total = periods.count
        let doneCount = periods.filter { $0.end <= now }.count
        let ws = data.weekStats()
        let lessonsValue: String = {
            switch info.phase {
            case .free: return "нет"
            case .done: return "\(total) ✓"
            case .before: return "\(total)"
            default: return "\(info.cur ?? doneCount) / \(total)"
            }
        }()
        let homeValue: String = {
            if let last = periods.last, info.phase != .done, info.phase != .free {
                return fmtCountdown(Int(last.end.timeIntervalSince(now)))
            }
            return "\(ws.count) ур."
        }()
        return HStack(spacing: 10) {
            AppTile(look: look, label: "📚 УРОКИ", value: lessonsValue)
            AppTile(look: look, label: info.phase == .done || info.phase == .free ? "🗓 ЗА НЕДЕЛЮ" : "🏁 ДО ДОМА", value: homeValue)
            if let ev = info.event {
                AppTile(look: look, label: "\(ev.emoji) \(ev.name.uppercased())",
                        value: ev.days == 0 ? "сегодня!" : "\(ev.days) \(daysWord(ev.days))")
            } else {
                AppTile(look: look, label: "⏱ ЗА НЕДЕЛЮ", value: "\(ws.minutes / 60) ч")
            }
        }
    }

    // MARK: отсчёты

    @ViewBuilder
    private func eventsStrip(data: AppData, now: Date, look: Look) -> some View {
        let evs = data.upcomingEvents(now)
        if evs.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(evs, id: \.self) { e in
                        HStack(spacing: 6) {
                            Text(e.emoji).font(.system(size: 16))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(e.name).font(rounded(12, .bold)).foregroundStyle(.white)
                                Text(e.days == 0 ? "сегодня!" : "через \(e.days) \(daysWord(e.days))")
                                    .font(rounded(11, .medium)).foregroundStyle(Color.white.opacity(0.65))
                            }
                        }
                        .glass(look, radius: 14, pad: 10)
                    }
                }
            }
        }
    }

    // MARK: список уроков

    private func lessonsCard(info: NowInfo, now: Date, look: Look, periods: [Period], data: AppData) -> some View {
        let L = listFor(info: info, periods: periods, now: now, data: data)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(L.head).font(rounded(12, .heavy)).foregroundStyle(look.accent)
                Spacer()
                if !L.other { DayDots(periods: periods, now: now, look: look) }
            }
            .padding(.bottom, 4)
            if L.list.isEmpty {
                Text("Уроков пока нет 🌴").font(rounded(15, .semibold)).foregroundStyle(Color.white.opacity(0.8))
            }
            ForEach(L.list, id: \.self) { p in
                LessonRow(p: p, now: now, big: true, otherDay: L.other, look: look)
                    .scaleEffect(1.12, anchor: .leading)
                    .padding(.vertical, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(look, radius: 22, pad: 14)
    }

    // MARK: Dynamic Island

    private func liveCard(look: Look) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DYNAMIC ISLAND И ЭКРАН БЛОКИРОВКИ").font(rounded(11, .heavy)).foregroundStyle(look.accent)
            Text("Таймер урока будет висеть наверху экрана и на экране блокировки весь учебный день.")
                .font(rounded(13, .medium)).foregroundStyle(Color.white.opacity(0.75))
            HStack(spacing: 10) {
                Button {
                    Task {
                        if !LiveManager.enabled {
                            liveMessage = "Live Activity выключены. Включи: Настройки → Расписание → Live Activity."
                            return
                        }
                        let ok = await LiveManager.sync(data: model.data, allowStart: true)
                        liveRunning = LiveManager.running
                        if !ok { liveMessage = "Сейчас уроков нет. Запусти утром — или включи автозапуск в настройках, тогда всё появится само, когда откроешь приложение." }
                    }
                } label: {
                    Label("Запустить", systemImage: "play.fill")
                        .font(rounded(15, .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(look.strong))
                        .foregroundStyle(Color.black.opacity(0.8))
                }
                Button {
                    Task {
                        await LiveManager.stop()
                        liveRunning = false
                    }
                } label: {
                    Label("Убрать", systemImage: "stop.fill")
                        .font(rounded(15, .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(look.cardFill))
                        .overlay(Capsule().stroke(look.cardStroke, lineWidth: 1))
                        .foregroundStyle(.white)
                }
            }
        }
        .glass(look, radius: 22, pad: 14)
    }
}

// MARK: - Главная карточка

struct HeroCard: View {
    let info: NowInfo
    let now: Date
    let look: Look

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                RingView(progress: info.frac(now), colors: look.ring, emoji: info.icon, size: 112)
                    .animation(.linear(duration: 1), value: info.frac(now))
                VStack(alignment: .leading, spacing: 4) {
                    Text(info.label).font(rounded(12, .heavy)).foregroundStyle(look.accent).lineLimit(2)
                    Text(info.title).font(rounded(28, .heavy)).foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.6).softShadow()
                }
            }

            if let t = info.target {
                countdown(Int(t.timeIntervalSince(now).rounded(.up)), caption: info.caption)
                if info.from != nil {
                    progressBar(info.frac(now))
                }
            } else if let ev = info.event {
                VStack(alignment: .leading, spacing: 2) {
                    if ev.days == 0 {
                        Text("Сегодня! \(ev.emoji)").font(rounded(46, .heavy)).foregroundStyle(.white).softShadow()
                    } else {
                        HStack(alignment: .lastTextBaseline, spacing: 8) {
                            Text("\(ev.days)").font(rounded(64, .heavy)).foregroundStyle(.white).softShadow()
                            Text(daysWord(ev.days)).font(rounded(24, .bold)).foregroundStyle(Color.white.opacity(0.9))
                        }
                    }
                    Text("до: \(ev.emoji) \(ev.name)").font(rounded(15, .semibold)).foregroundStyle(Color.white.opacity(0.8))
                }
                if let u = info.untilSchool {
                    Text("⏰ \(info.untilCaption): \(fmtCountdown(Int(u.timeIntervalSince(now))))")
                        .font(rounded(13, .semibold)).foregroundStyle(Color.white.opacity(0.7))
                        .contentTransition(.numericText(countsDown: true))
                }
            } else if let u = info.untilSchool {
                countdown(Int(u.timeIntervalSince(now)), caption: info.untilCaption)
            }

            if !info.next.isEmpty || !info.sub.isEmpty {
                Text(info.target != nil ? info.next : (info.sub.isEmpty ? info.next : info.sub + (info.next.isEmpty ? "" : "\n" + info.next)))
                    .font(rounded(14, .semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(look, radius: 26, pad: 18)
    }

    private func countdown(_ seconds: Int, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(fmtCountdown(seconds))
                .font(rounded(68, .heavy))
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy, value: seconds)
                .softShadow()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(caption).font(rounded(14, .medium)).foregroundStyle(Color.white.opacity(0.7))
        }
    }

    private func progressBar(_ f: Double) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(LinearGradient(colors: look.ring, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, g.size.width * f))
                    .animation(.linear(duration: 1), value: f)
            }
        }
        .frame(height: 8)
    }
}

struct AppTile: View {
    let look: Look
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(rounded(10, .heavy)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.6)
            Text(value).font(rounded(20, .heavy)).foregroundStyle(.white).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(look, radius: 18, pad: 12)
    }
}
