import Foundation
import SwiftUI
import WidgetKit

// Gene - Dec, 3, 2026: Shared App Group store and WidgetKit timeline builder
struct WidgetVerseItem: Codable {
  let book: String
  let chapter: Int
  let verse: Int
  let ref: String
  let text: String
}

struct WidgetPayload: Codable {
  let version: Int?
  let translation: String?
  let themePref: String?
  let isDark: Bool?
  let colorThemeName: String?
  let lightAccentHex: String?
  let darkAccentHex: String?
  let lightSurfaceHex: String?
  let darkSurfaceHex: String?
  let lightTintHex: String?
  let darkTintHex: String?
  let fontFamily: String?
  let isSerif: Bool?
  let updatedAt: String?
  let entries: [String: WidgetVerseItem]?
  let fallback: WidgetVerseItem?
}

struct ResolvedWidgetPalette {
  let background: Color
  let accent: Color
  let tint: Color
  let primaryText: Color
  let secondaryText: Color
}

struct WidgetAppearance {
  let translation: String
  let themePref: String
  let lightSurface: Color
  let darkSurface: Color
  let lightAccent: Color
  let darkAccent: Color
  let lightTint: Color
  let darkTint: Color
  let isSerif: Bool

  func palette(for colorScheme: ColorScheme) -> ResolvedWidgetPalette {
    let effectiveDark: Bool
    switch themePref {
    case "dark":
      effectiveDark = true
    case "light":
      effectiveDark = false
    default:
      effectiveDark = (colorScheme == .dark)
    }

    if effectiveDark {
      return ResolvedWidgetPalette(
        background: darkSurface,
        accent: darkAccent,
        tint: darkTint,
        primaryText: Color(hex: "#F2F2F2") ?? .white,
        secondaryText: Color(hex: "#A8ADB5") ?? Color.white.opacity(0.7)
      )
    }
    return ResolvedWidgetPalette(
      background: lightSurface,
      accent: lightAccent,
      tint: lightTint,
      primaryText: Color(hex: "#1A1A1A") ?? .black,
      secondaryText: Color(hex: "#5F6368") ?? Color.black.opacity(0.6)
    )
  }
}

struct VerseWidgetEntry: TimelineEntry {
  let date: Date
  let verse: WidgetVerseItem
  let appearance: WidgetAppearance
  let deepLinkURL: URL?
}

enum VerseWidgetStore {
  static let appGroupId = "group.dev.genexis.offlinebible"
  static let payloadKey = "votd_payload_json"

  private static let defaultVerse = WidgetVerseItem(
    book: "John",
    chapter: 3,
    verse: 16,
    ref: "John 3:16",
    text: "For God so loved the world, that he gave his only begotten Son, " +
      "that whosoever believeth in him should not perish, but have " +
      "everlasting life."
  )

  private static let defaultAppearance = WidgetAppearance(
    translation: "KJV",
    themePref: "light",
    lightSurface: Color(hex: "#FBF9F4") ?? .white,
    darkSurface: Color(hex: "#121212") ?? .black,
    lightAccent: Color(hex: "#0F52BA") ?? .blue,
    darkAccent: Color(hex: "#ADC6FF") ?? .blue,
    lightTint: Color(hex: "#E3ECFA") ?? Color.blue.opacity(0.12),
    darkTint: Color(hex: "#242830") ?? Color.white.opacity(0.1),
    isSerif: false
  )

  private static let dateKeyFormatter: DateFormatter = {
    let formatter = DateFormatter()
    // Gene - Dec, 25, 2026: force Gregorian calendar so yyyy-MM-dd keys match Dart on Buddhist/Japanese/Islamic iOS calendars
    // formatter.calendar = Calendar.current
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter
  }()

  static func loadPayload() -> WidgetPayload? {
    guard let defaults = UserDefaults(suiteName: appGroupId),
          let raw = defaults.string(forKey: payloadKey),
          let data = raw.data(using: .utf8) else {
      return nil
    }
    return try? JSONDecoder().decode(WidgetPayload.self, from: data)
  }

  static func placeholderEntry() -> VerseWidgetEntry {
    VerseWidgetEntry(
      date: Date(),
      verse: defaultVerse,
      appearance: defaultAppearance,
      deepLinkURL: deepLinkURL(for: defaultVerse)
    )
  }

  static func currentEntry() -> VerseWidgetEntry {
    entry(for: Date(), payload: loadPayload())
  }

  static func buildTimeline(from now: Date = Date()) -> Timeline<VerseWidgetEntry> {
    let payload = loadPayload()
    let calendar = Calendar.current
    let startOfToday = calendar.startOfDay(for: now)

    var entries: [VerseWidgetEntry] = [entry(for: now, payload: payload)]
    for dayOffset in 1...7 {
      if let midnight = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) {
        entries.append(entry(for: midnight, payload: payload))
      }
    }
    return Timeline(entries: entries, policy: .atEnd)
  }

  static func entry(for date: Date, payload: WidgetPayload?) -> VerseWidgetEntry {
    let verse = resolveVerse(for: date, payload: payload)
    let appearance = resolveAppearance(from: payload)
    return VerseWidgetEntry(
      date: date,
      verse: verse,
      appearance: appearance,
      deepLinkURL: deepLinkURL(for: verse)
    )
  }

  private static func resolveVerse(for date: Date, payload: WidgetPayload?) -> WidgetVerseItem {
    if let entries = payload?.entries, !entries.isEmpty {
      let key = dateKeyFormatter.string(from: date)
      if let exact = entries[key], !exact.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return exact
      }
      let sortedKeys = entries.keys.sorted()
      let dayOfYear = (Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1) - 1
      let index = max(0, dayOfYear) % sortedKeys.count
      if let cycled = entries[sortedKeys[index]] {
        return cycled
      }
    }
    if let fallback = payload?.fallback, !fallback.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return fallback
    }
    return defaultVerse
  }

  private static func resolveAppearance(from payload: WidgetPayload?) -> WidgetAppearance {
    guard let payload = payload else {
      return defaultAppearance
    }
    let translation = (payload.translation ?? "KJV").trimmingCharacters(in: .whitespacesAndNewlines)
    return WidgetAppearance(
      translation: translation.isEmpty ? "KJV" : translation,
      themePref: payload.themePref ?? "light",
      lightSurface: Color(hex: payload.lightSurfaceHex) ?? defaultAppearance.lightSurface,
      darkSurface: Color(hex: payload.darkSurfaceHex) ?? defaultAppearance.darkSurface,
      lightAccent: Color(hex: payload.lightAccentHex) ?? defaultAppearance.lightAccent,
      darkAccent: Color(hex: payload.darkAccentHex) ?? defaultAppearance.darkAccent,
      lightTint: Color(hex: payload.lightTintHex) ?? defaultAppearance.lightTint,
      darkTint: Color(hex: payload.darkTintHex) ?? defaultAppearance.darkTint,
      isSerif: payload.isSerif ?? false
    )
  }

  static func deepLinkURL(for verse: WidgetVerseItem) -> URL? {
    var components = URLComponents()
    components.scheme = "offlinebible"
    components.host = "verse"
    components.queryItems = [
      URLQueryItem(name: "book", value: verse.book),
      URLQueryItem(name: "chapter", value: String(verse.chapter)),
      URLQueryItem(name: "verse", value: String(verse.verse)),
    ]
    return components.url
  }
}

extension Color {
  init?(hex: String?) {
    guard let raw = hex?.trimmingCharacters(in: .whitespacesAndNewlines),
          !raw.isEmpty else {
      return nil
    }
    let cleaned = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
    guard cleaned.count == 6,
          let rgb = UInt64(cleaned, radix: 16) else {
      return nil
    }
    let red = Double((rgb >> 16) & 0xFF) / 255.0
    let green = Double((rgb >> 8) & 0xFF) / 255.0
    let blue = Double(rgb & 0xFF) / 255.0
    self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1.0)
  }
}
