import SwiftUI
import UIKit

// MARK: - Настройки

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var importMessage: String?
    @State private var confirmReset = false

    private var todayKey: String { DayKey.of(Date()) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink { TodayEditor() } label: { Label("Изменить уроки на сегодня", systemImage: "pencil") }
                    Toggle(isOn: todayOff) { Label("Сегодня выходной", systemImage: "sofa") }
                    if model.data.overrides[todayKey] != nil {
                        Button(role: .destructive) {
                            model.data.overrides[todayKey] = nil
                        } label: { Label("Сбросить изменения на сегодня", systemImage: "arrow.uturn.backward") }
                    }
                } header: { Text("Сегодня") } footer: { Text("Изменения на сегодня завтра пропадут сами.") }

                Section("Неделя") {
                    ForEach(0..<7, id: \.self) { i in
                        NavigationLink { WeekDayEditor(index: i) } label: {
                            HStack {
                                Text(DAYS_FULL[i])
                                Spacer()
                                Text(model.data.summary(for: model.data.week[i])).foregroundStyle(.secondary).font(.footnote)
                            }
                        }
                    }
                }

                Section {
                    ForEach(model.data.templates) { t in
                        NavigationLink { TemplateEditor(id: t.id) } label: {
                            HStack {
                                Text("«\(t.name)»")
                                Spacer()
                                Text(t.lessons.map { String($0.d) }.joined(separator: "/") + " мин")
                                    .foregroundStyle(.secondary).font(.footnote)
                            }
                        }
                    }
                    Button {
                        model.data.templates.append(LessonTemplate(name: "Новый", lessons: [10, 10, 20, 20, 10, 0].map { Lesson(d: 45, b: $0) }))
                    } label: { Label("Новый шаблон", systemImage: "plus") }
                } header: { Text("Шаблоны") } footer: { Text("Шаблон — это длительности уроков и перемен.") }

                Section("Фишки") {
                    NavigationLink { EventsEditor() } label: { Label("Мои отсчёты", systemImage: "hourglass") }
                    NavigationLink { NotifyEditor() } label: { Label("Уведомления", systemImage: "bell.badge") }
                    Picker(selection: $model.data.theme) {
                        ForEach(ThemeID.allCases) { Text($0.title).tag($0) }
                    } label: { Label("Тема", systemImage: "paintpalette") }
                    Toggle(isOn: $model.data.liveAuto) { Label("Dynamic Island включается сам", systemImage: "iphone.gen3") }
                }

                Section {
                    Button {
                        let text = UIPasteboard.general.string ?? ""
                        if let d = ScriptableImport.apply(text, to: model.data) {
                            model.data = d
                            importMessage = "Готово! Расписание перенесено из Scriptable."
                        } else {
                            importMessage = "В буфере нет данных из Scriptable. Сначала скопируй их (смотри инструкцию)."
                        }
                    } label: { Label("Импорт из Scriptable (из буфера)", systemImage: "square.and.arrow.down") }
                    HStack {
                        Label("Связь с виджетом", systemImage: "link")
                        Spacer()
                        Text(Store.linked ? "✅ есть" : "⚠️ нет").foregroundStyle(.secondary)
                    }
                    Button(role: .destructive) { confirmReset = true } label: {
                        Label("Сбросить все настройки", systemImage: "trash")
                    }
                } header: { Text("Данные") }
            }
            .navigationTitle("Настройки")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } }
            }
            .alert("Импорт", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
                Button("Ок", role: .cancel) {}
            } message: { Text(importMessage ?? "") }
            .confirmationDialog("Сбросить всё?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Сбросить", role: .destructive) { model.data = .default }
            } message: { Text("Шаблоны, предметы, отсчёты и изменения удалятся.") }
        }
    }

    private var todayOff: Binding<Bool> {
        Binding(
            get: { model.data.overrides[todayKey]?.off == true },
            set: { v in
                if v {
                    var o = model.data.overrides[todayKey] ?? TodayEditor.base(model.data)
                    o.off = true
                    model.data.overrides[todayKey] = o
                } else if var o = model.data.overrides[todayKey] {
                    o.off = false
                    model.data.overrides[todayKey] = o
                }
            })
    }
}

// MARK: - Редактор уроков (общий)

struct LessonsEditor: View {
    @Binding var startMin: Int
    @Binding var lessons: [Lesson]
    @Binding var subjects: [String]
    var showStart = true
    var showSubjects = true

    var body: some View {
        if showStart {
            Section("Начало") {
                DatePicker("Первый урок", selection: timeBinding, displayedComponents: .hourAndMinute)
            }
        }
        Section {
            ForEach(Array(lessons.indices), id: \.self) { i in
                VStack(alignment: .leading, spacing: 6) {
                    if showSubjects {
                        TextField("\(i + 1) урок — предмет", text: subjectBinding(i))
                            .font(.body.weight(.semibold))
                    } else {
                        Text("\(i + 1) урок").font(.body.weight(.semibold))
                    }
                    Stepper("Урок: \(value(i, \.d)) мин", value: lessonBinding(i, \.d), in: 1...240, step: 5)
                    if i < lessons.count - 1 {
                        Stepper("Перемена после: \(value(i, \.b)) мин", value: lessonBinding(i, \.b), in: 0...120, step: 5)
                    }
                }
                .padding(.vertical, 2)
            }
            .onDelete { idx in
                let sorted = idx.sorted(by: >)
                for i in sorted {
                    if i < lessons.count { lessons.remove(at: i) }
                    if i < subjects.count { subjects.remove(at: i) }
                }
                if let lastIdx = lessons.indices.last { lessons[lastIdx].b = 0 }
            }
            Button {
                if let lastIdx = lessons.indices.last, lessons[lastIdx].b == 0 { lessons[lastIdx].b = 10 }
                lessons.append(Lesson(d: lessons.last?.d ?? 45, b: 0))
            } label: { Label("Добавить урок", systemImage: "plus.circle.fill") }
                .disabled(lessons.count >= 15)
        } header: { Text("Уроки") } footer: { Text("Смахни урок влево, чтобы удалить.") }
    }

    private func value(_ i: Int, _ kp: KeyPath<Lesson, Int>) -> Int {
        i < lessons.count ? lessons[i][keyPath: kp] : 0
    }

    private func lessonBinding(_ i: Int, _ kp: WritableKeyPath<Lesson, Int>) -> Binding<Int> {
        Binding(
            get: { i < lessons.count ? lessons[i][keyPath: kp] : 0 },
            set: { v in if i < lessons.count { lessons[i][keyPath: kp] = v } })
    }

    private func subjectBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: { i < subjects.count ? subjects[i] : "" },
            set: { v in
                while subjects.count <= i { subjects.append("") }
                subjects[i] = v
            })
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: { appCal.startOfDay(for: Date()).addingTimeInterval(TimeInterval(startMin * 60)) },
            set: { d in
                let c = appCal.dateComponents([.hour, .minute], from: d)
                startMin = (c.hour ?? 8) * 60 + (c.minute ?? 30)
            })
    }
}

// MARK: - Сегодня

struct TodayEditor: View {
    @EnvironmentObject var model: AppModel
    private var key: String { DayKey.of(Date()) }

    static func base(_ data: AppData) -> DayOverride {
        let today = Date()
        if let w = data.week[weekdayIndex(today)], let t = data.template(w.templateID) {
            return DayOverride(off: false, startMin: w.startMin, lessons: t.lessons, subjects: w.subjects)
        }
        let t = data.templates[0]
        return DayOverride(off: false, startMin: 510, lessons: t.lessons, subjects: [])
    }

    var body: some View {
        Form {
            Section {
                Text("Изменения только на сегодня. Завтра снова будет обычное расписание.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Быстро: уроки сегодня по шаблону") {
                ForEach(model.data.templates) { t in
                    Button("⏱ «\(t.name)» — \(t.lessons.map { String($0.d) }.joined(separator: "/")) мин") {
                        var o = current
                        o.lessons = t.lessons
                        o.off = false
                        model.data.overrides[key] = o
                    }
                }
            }
            LessonsEditor(startMin: bind(\.startMin), lessons: bind(\.lessons), subjects: bind(\.subjects))
        }
        .navigationTitle("Сегодня")
        .onAppear {
            if model.data.overrides[key] == nil {
                var o = TodayEditor.base(model.data)
                if let r = model.data.resolved(for: Date()) {
                    o.startMin = r.startMin
                    o.lessons = r.lessons
                    o.subjects = r.subjects
                }
                model.data.overrides[key] = o
            }
        }
    }

    private var current: DayOverride { model.data.overrides[key] ?? TodayEditor.base(model.data) }

    private func bind<T>(_ kp: WritableKeyPath<DayOverride, T>) -> Binding<T> {
        Binding(
            get: { current[keyPath: kp] },
            set: { v in
                var o = current
                o[keyPath: kp] = v
                o.off = false
                model.data.overrides[key] = o
            })
    }
}

// MARK: - День недели

struct WeekDayEditor: View {
    @EnvironmentObject var model: AppModel
    let index: Int

    var body: some View {
        Form {
            Toggle("Учебный день", isOn: Binding(
                get: { model.data.week[index] != nil },
                set: { v in model.data.week[index] = v ? WeekDay(startMin: 510, templateID: model.data.templates[0].id) : nil }))

            if let w = model.data.week[index] {
                Section {
                    DatePicker("Начало", selection: Binding(
                        get: { appCal.startOfDay(for: Date()).addingTimeInterval(TimeInterval(w.startMin * 60)) },
                        set: { d in
                            let c = appCal.dateComponents([.hour, .minute], from: d)
                            model.data.week[index]?.startMin = (c.hour ?? 8) * 60 + (c.minute ?? 30)
                        }), displayedComponents: .hourAndMinute)
                    Picker("Шаблон", selection: Binding(
                        get: { w.templateID },
                        set: { v in model.data.week[index]?.templateID = v })) {
                        ForEach(model.data.templates) { t in Text("«\(t.name)» · \(t.lessons.count) ур.").tag(t.id) }
                    }
                    Text(model.data.summary(for: w)).foregroundStyle(.secondary)
                }
                Section("Предметы") {
                    let count = model.data.template(w.templateID)?.lessons.count ?? 0
                    ForEach(0..<count, id: \.self) { i in
                        HStack {
                            Text(iconFor(i < w.subjects.count ? w.subjects[i] : ""))
                            TextField("\(i + 1) урок", text: Binding(
                                get: {
                                    let s = model.data.week[index]?.subjects ?? []
                                    return i < s.count ? s[i] : ""
                                },
                                set: { v in
                                    guard var wd = model.data.week[index] else { return }
                                    while wd.subjects.count <= i { wd.subjects.append("") }
                                    wd.subjects[i] = v
                                    model.data.week[index] = wd
                                }))
                        }
                    }
                }
                Section {
                    Menu {
                        ForEach(0..<7, id: \.self) { j in
                            if j != index {
                                Button(DAYS_FULL[j]) { model.data.week[j] = model.data.week[index] }
                            }
                        }
                    } label: { Label("Скопировать этот день на…", systemImage: "doc.on.doc") }
                }
            }
        }
        .navigationTitle(DAYS_FULL[index])
    }
}

// MARK: - Шаблон

struct TemplateEditor: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let id: String

    private var idx: Int? { model.data.templates.firstIndex { $0.id == id } }

    var body: some View {
        Form {
            if let i = idx {
                Section("Название") {
                    TextField("Название", text: Binding(
                        get: { model.data.templates[safe: i]?.name ?? "" },
                        set: { v in if i < model.data.templates.count { model.data.templates[i].name = v } }))
                }
                LessonsEditor(
                    startMin: .constant(510),
                    lessons: Binding(
                        get: { model.data.templates[safe: i]?.lessons ?? [] },
                        set: { v in if i < model.data.templates.count { model.data.templates[i].lessons = v } }),
                    subjects: .constant([]),
                    showStart: false,
                    showSubjects: false)
                if model.data.templates.count > 1 {
                    Section {
                        Button("Удалить шаблон", role: .destructive) {
                            guard let fallback = model.data.templates.first(where: { $0.id != id })?.id else { return }
                            var d = model.data
                            for k in 0..<7 where d.week[k]?.templateID == id { d.week[k]?.templateID = fallback }
                            d.templates.removeAll { $0.id == id }
                            model.data = d
                            dismiss()
                        }
                    } footer: { Text("Дни с этим шаблоном перейдут на другой.") }
                }
            }
        }
        .navigationTitle("Шаблон")
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Отсчёты

struct EventsEditor: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let now = Date()
        let occ = model.data.upcomingEvents(now)
        Form {
            Section {
                ForEach(model.data.events) { e in
                    NavigationLink { EventEdit(id: e.id) } label: {
                        HStack {
                            Text(e.emoji).font(.title2)
                            VStack(alignment: .leading) {
                                Text(e.name).font(.body.weight(.semibold))
                                if let o = occ.first(where: { $0.name == e.name && $0.emoji == (e.emoji.isEmpty ? "🎉" : e.emoji) }) {
                                    Text(o.days == 0 ? "сегодня!" : "через \(o.days) \(daysWord(o.days)) · \(fmtDate(o.date))")
                                        .font(.footnote).foregroundStyle(.secondary)
                                } else {
                                    Text("уже прошло").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .onDelete { model.data.events.remove(atOffsets: $0) }
                Button {
                    let d = appCal.date(byAdding: .day, value: 7, to: now) ?? now
                    model.data.events.append(CountdownEvent(name: "Новое событие", emoji: "🎉",
                                                            month: appCal.component(.month, from: d),
                                                            day: appCal.component(.day, from: d),
                                                            year: appCal.component(.year, from: d)))
                } label: { Label("Добавить отсчёт", systemImage: "plus") }
            } footer: {
                Text("Самый близкий отсчёт показывается на виджете. Добавь каникулы, день рождения, контрольную…")
            }
        }
        .navigationTitle("Мои отсчёты")
    }
}

struct EventEdit: View {
    @EnvironmentObject var model: AppModel
    let id: String

    private var i: Int? { model.data.events.firstIndex { $0.id == id } }

    var body: some View {
        Form {
            if let i = i {
                Section {
                    TextField("Название", text: field(i, \.name))
                    TextField("Эмодзи", text: field(i, \.emoji))
                    DatePicker("Дата", selection: dateBinding(i), displayedComponents: .date)
                    Toggle("Повторять каждый год", isOn: Binding(
                        get: { model.data.events[safe: i]?.year == nil },
                        set: { v in
                            guard i < model.data.events.count else { return }
                            model.data.events[i].year = v ? nil : appCal.component(.year, from: Date())
                        }))
                }
            }
        }
        .navigationTitle("Отсчёт")
    }

    private func field(_ i: Int, _ kp: WritableKeyPath<CountdownEvent, String>) -> Binding<String> {
        Binding(
            get: { model.data.events[safe: i]?[keyPath: kp] ?? "" },
            set: { v in if i < model.data.events.count { model.data.events[i][keyPath: kp] = v } })
    }

    private func dateBinding(_ i: Int) -> Binding<Date> {
        Binding(
            get: {
                guard let e = model.data.events[safe: i] else { return Date() }
                let y = e.year ?? appCal.component(.year, from: Date())
                return appCal.date(from: DateComponents(year: y, month: e.month, day: e.day)) ?? Date()
            },
            set: { d in
                guard i < model.data.events.count else { return }
                model.data.events[i].month = appCal.component(.month, from: d)
                model.data.events[i].day = appCal.component(.day, from: d)
                if model.data.events[i].year != nil { model.data.events[i].year = appCal.component(.year, from: d) }
            })
    }
}

// MARK: - Уведомления

struct NotifyEditor: View {
    @EnvironmentObject var model: AppModel
    @State private var beforeText = ""
    @State private var sent = false

    var body: some View {
        Form {
            Toggle("Уведомления включены", isOn: $model.data.notify.on)
            Section {
                TextField("Например: 5, 1", text: $beforeText)
                    .keyboardType(.numbersAndPunctuation)
                    .onSubmit(applyBefore)
            } header: { Text("За сколько минут до урока") } footer: { Text("Можно несколько через запятую. Пусто — не напоминать.") }
            Section {
                Stepper(model.data.notify.endSoon == 0 ? "До конца урока: выкл" : "До конца урока: за \(model.data.notify.endSoon) мин",
                        value: $model.data.notify.endSoon, in: 0...30)
                Toggle("🔔 Звонок на перемену", isOn: $model.data.notify.bell)
                Toggle("🎉 «Уроки закончились»", isOn: $model.data.notify.done)
                Toggle("🎄 Напоминать об отсчётах", isOn: $model.data.notify.events)
            }
            Section {
                Button(sent ? "Отправлено — жди 5 секунд" : "🧪 Прислать тестовое уведомление") {
                    sent = true
                    Task { await Notifier.test() }
                }
            } footer: { Text("Если не пришло — разреши уведомления: Настройки iPhone → Расписание → Уведомления.") }
        }
        .navigationTitle("Уведомления")
        .onAppear { beforeText = model.data.notify.before.map(String.init).joined(separator: ", ") }
        .onDisappear(perform: applyBefore)
    }

    private func applyBefore() {
        let nums = beforeText.split(whereSeparator: { ", ;".contains($0) }).compactMap { Int($0) }.filter { $0 >= 1 && $0 <= 120 }
        let uniq = Array(Set(nums)).sorted(by: >).prefix(4)
        model.data.notify.before = Array(uniq)
    }
}
