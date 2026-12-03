import SwiftUI
import WidgetKit

// Gene - Dec, 3, 2026: SwiftUI WidgetKit views for small, medium, and large Verse of the Day widgets
@main
struct VerseWidgetBundle: WidgetBundle {
  var body: some Widget {
    VerseOfTheDayWidget()
  }
}

struct VerseTimelineProvider: TimelineProvider {
  func placeholder(in context: Context) -> VerseWidgetEntry {
    VerseWidgetStore.placeholderEntry()
  }

  func getSnapshot(in context: Context, completion: @escaping (VerseWidgetEntry) -> Void) {
    completion(VerseWidgetStore.currentEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<VerseWidgetEntry>) -> Void) {
    completion(VerseWidgetStore.buildTimeline())
  }
}

struct VerseOfTheDayWidget: Widget {
  let kind: String = "VerseOfTheDayWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: VerseTimelineProvider()) { entry in
      VerseWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Verse of the Day")
    .description("Read today's Bible verse in your selected translation and theme.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .disableContentMarginsIfAvailable()
  }
}

struct VerseWidgetEntryView: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var colorScheme

  let entry: VerseWidgetEntry

  var body: some View {
    let palette = entry.appearance.palette(for: colorScheme)
    let fontDesign: Font.Design = entry.appearance.isSerif ? .serif : .default

    Group {
      switch family {
      case .systemSmall:
        smallView(palette: palette, fontDesign: fontDesign)
      case .systemLarge:
        largeView(palette: palette, fontDesign: fontDesign)
      default:
        mediumView(palette: palette, fontDesign: fontDesign)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .modifier(WidgetCardBackground(color: palette.background))
    .widgetURL(entry.deepLinkURL)
  }

  private func smallView(palette: ResolvedWidgetPalette, fontDesign: Font.Design) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 5) {
        Image(systemName: "sun.max.fill")
          .font(.system(size: 11, weight: .semibold))
          .foregroundColor(palette.accent)
        Text("DAILY VERSE")
          .font(.system(size: 10, weight: .bold))
          .tracking(0.8)
          .foregroundColor(palette.accent)
          .lineLimit(1)
      }

      Spacer(minLength: 2)

      Text("\"\(entry.verse.text)\"")
        .font(.system(size: 13, weight: .regular, design: fontDesign))
        .italic()
        .foregroundColor(palette.primaryText)
        .lineSpacing(2)
        .lineLimit(5)
        .minimumScaleFactor(0.85)

      Spacer(minLength: 2)

      Text(entry.verse.ref)
        .font(.system(size: 12, weight: .bold))
        .foregroundColor(palette.accent)
        .lineLimit(1)
    }
    .padding(14)
  }

  private func mediumView(palette: ResolvedWidgetPalette, fontDesign: Font.Design) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        Image(systemName: "sun.max.fill")
          .font(.system(size: 13, weight: .semibold))
          .foregroundColor(palette.accent)
        Text("VERSE OF THE DAY")
          .font(.system(size: 11, weight: .bold))
          .tracking(0.9)
          .foregroundColor(palette.accent)
          .lineLimit(1)
        Spacer()
        translationChip(palette: palette, fontSize: 10)
      }

      Spacer(minLength: 2)

      Text("\"\(entry.verse.text)\"")
        .font(.system(size: 15, weight: .regular, design: fontDesign))
        .italic()
        .foregroundColor(palette.primaryText)
        .lineSpacing(3)
        .lineLimit(4)
        .minimumScaleFactor(0.82)

      Spacer(minLength: 2)

      HStack {
        Spacer()
        Text(entry.verse.ref)
          .font(.system(size: 13, weight: .bold))
          .foregroundColor(palette.accent)
          .lineLimit(1)
      }
    }
    .padding(16)
  }

  private func largeView(palette: ResolvedWidgetPalette, fontDesign: Font.Design) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        Image(systemName: "sun.max.fill")
          .font(.system(size: 15, weight: .semibold))
          .foregroundColor(palette.accent)
        Text("VERSE OF THE DAY")
          .font(.system(size: 12, weight: .bold))
          .tracking(1.0)
          .foregroundColor(palette.accent)
          .lineLimit(1)
        Spacer()
        translationChip(palette: palette, fontSize: 11)
      }

      RoundedRectangle(cornerRadius: 2)
        .fill(palette.accent)
        .frame(width: 32, height: 3)

      Spacer(minLength: 4)

      Text("\"\(entry.verse.text)\"")
        .font(.system(size: 18, weight: .regular, design: fontDesign))
        .italic()
        .foregroundColor(palette.primaryText)
        .lineSpacing(5)
        .lineLimit(9)
        .minimumScaleFactor(0.8)

      Spacer(minLength: 4)

      HStack {
        Text(entry.verse.ref)
          .font(.system(size: 14, weight: .bold))
          .foregroundColor(palette.accent)
          .lineLimit(1)
        Spacer()
        Text("Read chapter")
          .font(.system(size: 12, weight: .semibold))
          .foregroundColor(palette.secondaryText)
      }
    }
    .padding(20)
  }

  private func translationChip(palette: ResolvedWidgetPalette, fontSize: CGFloat) -> some View {
    Text(entry.appearance.translation)
      .font(.system(size: fontSize, weight: .bold))
      .foregroundColor(palette.accent)
      .padding(.horizontal, 8)
      .padding(.vertical, 3)
      .background(
        Capsule().fill(palette.tint)
      )
  }
}

private struct WidgetCardBackground: ViewModifier {
  let color: Color

  func body(content: Content) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      content.containerBackground(for: .widget) {
        color
      }
    } else {
      content.background(color)
    }
  }
}

private extension WidgetConfiguration {
  func disableContentMarginsIfAvailable() -> some WidgetConfiguration {
    if #available(iOSApplicationExtension 17.0, *) {
      return self.contentMarginsDisabled()
    } else {
      return self
    }
  }
}
