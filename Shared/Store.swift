import Foundation
import WidgetKit

// MARK: - Общая папка приложения и виджета (App Group)
//
// При установке через Sideloadly/AltStore идентификатор группы может поменяться,
// поэтому сначала читаем его из встроенного профиля подписи (embedded.mobileprovision),
// а уже потом берём значение по умолчанию из Info.plist.

enum AppGroup {
    static let id: String? = resolve()

    private static func resolve() -> String? {
        var candidates: [String] = []
        if let g = fromProvision() { candidates.append(contentsOf: g) }
        if let g = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String { candidates.append(g) }
        for g in candidates where !g.contains("*") {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) != nil { return g }
        }
        return nil
    }

    private static func fromProvision() -> [String]? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let raw = try? Data(contentsOf: url),
              let text = String(data: raw, encoding: .isoLatin1),
              let a = text.range(of: "<?xml"),
              let b = text.range(of: "</plist>", range: a.upperBound..<text.endIndex),
              let xml = String(text[a.lowerBound..<b.upperBound]).data(using: .isoLatin1),
              let obj = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil),
              let plist = obj as? [String: Any],
              let ent = plist["Entitlements"] as? [String: Any],
              let groups = ent["com.apple.security.application-groups"] as? [String]
        else { return nil }
        return groups
    }
}

enum Store {
    private static let key = "appData.v1"

    static var linked: Bool { AppGroup.id != nil }

    static var defaults: UserDefaults {
        if let g = AppGroup.id, let d = UserDefaults(suiteName: g) { return d }
        return .standard
    }

    static func load() -> AppData {
        var d = AppData.default
        if let raw = defaults.data(forKey: key),
           let dec = try? JSONDecoder().decode(AppData.self, from: raw) {
            d = dec
        }
        let today = DayKey.of(Date())
        d.overrides = d.overrides.filter { $0.key >= today }
        d.normalize()
        return d
    }

    static func save(_ d: AppData) {
        if let raw = try? JSONEncoder().encode(d) { defaults.set(raw, forKey: key) }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
