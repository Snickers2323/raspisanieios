import ActivityKit
import WidgetKit
import SwiftUI

// MARK: - Live Activity: экран блокировки + Dynamic Island
//
// Пока идёт урок — показываем урок с таймером до звонка.
// Если приложение не успело обновить активность после звонка (она «устарела»),
// показываем весь учебный день: прогресс и сколько осталось до конца уроков. Это всегда верно.

private struct LiveShown {
    let title: String
    let label: String
    let icon: String
    let next: String
    let caption: String
    let from: Date
    let to: Date
    let accent: Color
    let a: Color
    let b: Color

    init(_ s: LessonAttributes.ContentState, stale: Bool) {
        let vivid = s.theme == ThemeID.vivid.rawValue
        accent = vivid ? .white : Color(hex: mixHex(s.colorA, "#FFFFFF", 0.38))
        a = Color(hex: s.colorA)
        b = Color(hex: s.colorB)
        if stale {
            title = "Учебный день"
            label = "ИДУТ УРОКИ"
            icon = "🏫"
            next = "Открой приложение — покажу текущий урок"
            caption = "до конца уроков"
            from = s.dayStart
            to = max(s.dayEnd, s.dayStart.addingTimeInterval(60))
        } else {
            title = s.title
            label = s.label
            icon = s.icon
            next = s.next
            caption = s.caption
            from = s.from
            to = max(s.to, s.from.addingTimeInterval(1))
        }
    }
}

private func liveBar(_ v: LiveShown) -> some View {
    ProgressView(timerInterval: v.from...v.to, countsDown: false,
                 label: { EmptyView() }, currentValueLabel: { EmptyView() })
        .progressViewStyle(.linear)
        .tint(v.accent)
}

private func liveTimer(_ v: LiveShown, size: CGFloat) -> some View {
    Text(timerInterval: v.from...v.to, countsDown: true)
        .font(rounded(size, .heavy))
        .monospacedDigit()
        .foregroundStyle(.white)
}

struct LessonLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LessonAttributes.self) { context in
            LiveLockView(v: LiveShown(context.state, stale: context.isStale))
                .activityBackgroundTint(Color(hex: "#0B0C18").opacity(0.82))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let v = LiveShown(context.state, stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(v.icon).font(.system(size: 34)).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    liveTimer(v, size: 24)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 96, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(v.label).font(rounded(10, .heavy)).foregroundStyle(v.accent).lineLimit(1)
                        Text(v.title).font(rounded(17, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        liveBar(v)
                        Text(v.next).font(rounded(12, .semibold)).foregroundStyle(Color.white.opacity(0.75)).lineLimit(1)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Text(v.icon)
            } compactTrailing: {
                Text(timerInterval: v.from...v.to, countsDown: true)
                    .font(rounded(13, .bold))
                    .monospacedDigit()
                    .foregroundStyle(v.accent)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 46)
            } minimal: {
                Text(v.icon)
            }
            .keylineTint(v.accent)
        }
    }
}

private struct LiveLockView: View {
    let v: LiveShown

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(LinearGradient(colors: [v.a, v.b], startPoint: .topLeading, endPoint: .bottomTrailing))
                Text(v.icon).font(.system(size: 26))
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(v.label).font(rounded(10, .heavy)).foregroundStyle(v.accent).lineLimit(1)
                Text(v.title).font(rounded(18, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                liveBar(v).padding(.top, 2)
                Text(v.next).font(rounded(11, .semibold)).foregroundStyle(Color.white.opacity(0.7)).lineLimit(1)
            }

            VStack(alignment: .trailing, spacing: 2) {
                liveTimer(v, size: 28)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 104, alignment: .trailing)
                Text(v.caption).font(rounded(10, .medium)).foregroundStyle(Color.white.opacity(0.65)).lineLimit(1)
            }
        }
        .padding(16)
        .background(
            LinearGradient(colors: [v.a.opacity(0.45), v.b.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
    }
}
