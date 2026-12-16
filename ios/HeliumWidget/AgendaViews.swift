import SwiftUI
import WidgetKit

struct AgendaWidgetView: View {
  let entry: AgendaEntry

  @Environment(\.widgetFamily) private var family

  var body: some View {
    switch family {
    case .accessoryInline:
      AgendaInlineView(entry: entry)
        .containerBackground(for: .widget) { Color.clear }
    case .accessoryRectangular:
      AgendaRectangularView(entry: entry)
        .containerBackground(for: .widget) { Color.clear }
    default:
      AgendaHomeView(entry: entry)
    }
  }
}

// MARK: - Home screen

private struct AgendaHomeView: View {
  let entry: AgendaEntry

  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast

  private var palette: AgendaPalette { AgendaPalette(colorScheme: colorScheme, contrast: contrast) }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        AgendaHeader(family: family, palette: palette, strings: entry.strings)
          .linked(to: AgendaLinks.planner, in: family)
        Spacer(minLength: 0)
        if family.showsDetails, let todayLabel = entry.content?.todayLabel {
          Text(todayLabel)
            .font(AgendaFont.regular(11))
            .foregroundStyle(palette.muted)
            .lineLimit(1)
        }
      }
      main
      if let staleDays = entry.content?.staleDays {
        Text(String(localized: "Updated \(staleDays)d ago", bundle: entry.strings))
          .font(AgendaFont.regular(10))
          .foregroundStyle(palette.muted)
          .accessibilityLabel(String(localized: "Updated \(staleDays) days ago", bundle: entry.strings))
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .containerBackground(for: .widget) { palette.surface }
    .widgetURL(entry.content == nil ? nil : AgendaLinks.planner)
  }

  @ViewBuilder
  private var main: some View {
    switch entry.state {
    case .missing:
      AgendaMessage(
        symbol: "arrow.up.forward.app", text: String(localized: "Open Helium to see what's due", bundle: entry.strings),
        palette: palette)
    case .signedOut:
      AgendaMessage(
        symbol: "person.crop.circle", text: String(localized: "Sign in to Helium", bundle: entry.strings),
        palette: palette)
    case .loaded:
      if let content = entry.content, !content.isEmpty {
        GeometryReader { proxy in
          AgendaList(
            layout: AgendaLayout(content: content, family: family, height: proxy.size.height),
            family: family, palette: palette)
        }
      } else {
        AgendaMessage(
          symbol: "checkmark.circle", text: String(localized: "All caught up", bundle: entry.strings), palette: palette)
      }
    }
  }
}

private struct AgendaHeader: View {
  let family: WidgetFamily
  let palette: AgendaPalette
  let strings: Bundle

  var body: some View {
    HStack(spacing: 6) {
      Image("HeliumLogo")
        .resizable()
        .desaturatedWhenAccented()
        .frame(width: 20, height: 20)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .accessibilityHidden(true)
      Text(String(localized: "Agenda", bundle: strings))
        .font(AgendaFont.title(17))
        .foregroundStyle(palette.onSurface)
    }
    .frame(height: 22)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(
      family == .systemSmall
        ? String(localized: "Agenda", bundle: strings) : String(localized: "Open Planner", bundle: strings))
    .accessibilityAddTraits(.isHeader)
  }
}

private struct AgendaMessage: View {
  let symbol: String
  let text: String
  let palette: AgendaPalette

  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: symbol)
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(palette.primary)
        .accessibilityHidden(true)
      Text(text)
        .font(AgendaFont.medium(13))
        .foregroundStyle(palette.onSurface)
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// The groups and rows that fit the space left under the header, measured in the fixed font sizes' line heights
/// (Poppins renders 1.5 times its point size).
struct AgendaLayout {
  struct FittedGroup {
    let group: AgendaGroup
    let items: [AgendaItem]
    let olderOverdueCount: Int
  }

  static let headerHeight: CGFloat = 15
  static let rowHeight: CGFloat = 36
  static let markerSize: CGFloat = 18
  static let markerColumnWidth: CGFloat = 26
  static let noteHeight: CGFloat = 17
  static let groupSpacing: CGFloat = 6
  static let rowSpacing: CGFloat = 4

  let groups: [FittedGroup]
  let moreCount: Int
  let showsNothingUpcoming: Bool
  let showsClass: Bool
  let today: String
  let days: [String: AgendaDay]
  let strings: Bundle

  init(content: AgendaContent, family: WidgetFamily, height: CGFloat) {
    today = content.today
    days = content.days
    strings = content.strings
    showsClass = family.showsDetails

    var remaining = height
    var fitted: [FittedGroup] = []
    var fitsAll = true
    for (index, group) in content.groups.enumerated() {
      let headerCost = Self.headerHeight + (fitted.isEmpty ? 0 : Self.groupSpacing)
      if group.isOverdue {
        let room = remaining - headerCost
        let todayCost = Self.firstRowCost(of: content.groups.dropFirst(index + 1).first, today: content.today)
        guard
          let overdue = Self.fitOverdue(group, olderOverdueCount: content.olderOverdueCount, room: room - todayCost)
            ?? Self.fitOverdue(group, olderOverdueCount: content.olderOverdueCount, room: room)
        else {
          fitsAll = false
          break
        }
        remaining = room - overdue.cost
        fitted.append(overdue.group)
        if overdue.group.items.count < group.items.count {
          fitsAll = false
        }
        continue
      }

      let firstLineCost = Self.rowSpacing + (group.items.isEmpty ? Self.noteHeight : Self.rowHeight)
      guard remaining >= headerCost + firstLineCost else {
        fitsAll = false
        break
      }
      remaining -= headerCost

      var items: [AgendaItem] = []
      for item in group.items {
        guard remaining >= Self.rowSpacing + Self.rowHeight else { break }
        remaining -= Self.rowSpacing + Self.rowHeight
        items.append(item)
      }
      fitted.append(FittedGroup(group: group, items: items, olderOverdueCount: 0))
      if items.count < group.items.count {
        fitsAll = false
        break
      }
    }
    var moreCount =
      content.groups.filter { !$0.isOverdue }.reduce(0) { $0 + $1.items.count }
      - fitted.filter { !$0.group.isOverdue }.reduce(0) { $0 + $1.items.count }
    let footerCost = Self.groupSpacing + Self.noteHeight
    while moreCount > 0, remaining < footerCost, let last = fitted.last, !last.group.isOverdue {
      let isFirstUpcoming = !fitted.dropLast().contains { !$0.group.isOverdue }
      if last.items.count > 1 {
        fitted[fitted.count - 1] = FittedGroup(
          group: last.group, items: Array(last.items.dropLast()), olderOverdueCount: 0)
        remaining += Self.rowSpacing + Self.rowHeight
      } else if isFirstUpcoming {
        break
      } else {
        fitted.removeLast()
        remaining += Self.groupSpacing + Self.headerHeight + Self.rowSpacing + Self.rowHeight
      }
      moreCount += 1
    }
    self.moreCount = remaining >= footerCost ? moreCount : 0
    groups = fitted
    showsNothingUpcoming = !content.hasUpcoming && fitsAll && remaining >= Self.groupSpacing + Self.noteHeight * 2
  }

  private static func fitOverdue(_ group: AgendaGroup, olderOverdueCount: Int, room: CGFloat)
    -> (group: FittedGroup, cost: CGFloat)?
  {
    for shown in stride(from: group.items.count, through: 0, by: -1) {
      let hidden = olderOverdueCount + group.items.count - shown
      guard shown > 0 || hidden > 0 else { break }
      let cost = CGFloat(shown) * (rowSpacing + rowHeight) + (hidden > 0 ? rowSpacing + noteHeight : 0)
      if cost <= room {
        return (FittedGroup(group: group, items: Array(group.items.suffix(shown)), olderOverdueCount: hidden), cost)
      }
    }
    return nil
  }

  private static func firstRowCost(of group: AgendaGroup?, today: String) -> CGFloat {
    guard let group, group.items.first?.day == today else { return 0 }
    return groupSpacing + headerHeight + rowSpacing + rowHeight
  }
}

private struct AgendaList: View {
  let layout: AgendaLayout
  let family: WidgetFamily
  let palette: AgendaPalette

  var body: some View {
    VStack(alignment: .leading, spacing: AgendaLayout.groupSpacing) {
      ForEach(layout.groups, id: \.group.id) { fitted in
        VStack(alignment: .leading, spacing: AgendaLayout.rowSpacing) {
          AgendaGroupHeader(group: fitted.group, palette: palette)
          ForEach(fitted.items) { item in
            AgendaRow(
              item: item, today: layout.today, days: layout.days, showsClass: layout.showsClass, family: family,
              palette: palette, strings: layout.strings)
          }
          if fitted.olderOverdueCount > 0 {
            let spoken =
              fitted.items.isEmpty
              ? String(localized: "\(fitted.olderOverdueCount) overdue", bundle: layout.strings)
              : String(localized: "\(fitted.olderOverdueCount) more", bundle: layout.strings)
            AgendaNote(
              text: fitted.items.isEmpty
                ? spoken
                : String(localized: "+\(fitted.olderOverdueCount) more", bundle: layout.strings),
              lineLimit: 1, palette: palette)
              .accessibilityLabel(spoken)
              .accessibilityInputLabels([
                Text(spoken), Text(String(localized: "Open Planner", bundle: layout.strings)),
              ])
              .linked(to: AgendaLinks.overdueTodos, in: family)
          }
        }
      }
      if layout.moreCount > 0 {
        let spoken = String(localized: "\(layout.moreCount) more", bundle: layout.strings)
        AgendaNote(
          text: String(localized: "+\(layout.moreCount) more", bundle: layout.strings), lineLimit: 1, palette: palette)
          .accessibilityLabel(spoken)
          .accessibilityInputLabels([Text(spoken), Text(String(localized: "Open Planner", bundle: layout.strings))])
          .linked(to: AgendaLinks.planner, in: family)
      }
      if layout.showsNothingUpcoming {
        AgendaNote(
          text: String(localized: "Nothing due in the next 7 days", bundle: layout.strings), lineLimit: 2,
          palette: palette)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct AgendaGroupHeader: View {
  let group: AgendaGroup
  let palette: AgendaPalette

  var body: some View {
    HStack(spacing: 4) {
      if group.isOverdue {
        Image(systemName: "exclamationmark.triangle.fill")
          .font(.system(size: 9, weight: .semibold))
      }
      Text(group.title.uppercased())
        .tracking(0.6)
    }
    .font(AgendaFont.semiBold(10))
    .foregroundStyle(group.isOverdue ? palette.error : palette.muted)
    .frame(height: AgendaLayout.headerHeight)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(group.title)
    .accessibilityAddTraits(.isHeader)
  }
}

/// Touch devices toggle from the whole checkbox column, as the app's Agenda does; with a pointer (the iPad app on a
/// Mac) only the checkbox toggles. The rest of the row opens the assignment. The toggle draws the whole row, so the
/// title's strikethrough and the fade change with the box the moment it's tapped, rather than when the widget next
/// redraws; the link that opens the assignment lies over the details. The small widget has no links, so there the
/// toggle draws only the checkbox and a tap on the details opens the Planner.
private struct AgendaRow: View {
  let item: AgendaItem
  let today: String
  let days: [String: AgendaDay]
  let showsClass: Bool
  let family: WidgetFamily
  let palette: AgendaPalette
  let strings: Bundle

  var body: some View {
    let fillsColumn = !ProcessInfo.processInfo.isiOSAppOnMac
    Group {
      if family == .systemSmall {
        HStack(spacing: 0) {
          checkboxToggle(fillsColumn: fillsColumn, drawsDetails: false)
          opensItem(
            details(completed: item.completed)
              .padding(.leading, fillsColumn ? 0 : AgendaLayout.markerColumnWidth - AgendaLayout.markerSize))
        }
        .opacity(item.completed ? palette.completedOpacity : 1)
      } else {
        ZStack(alignment: .leading) {
          checkboxToggle(fillsColumn: fillsColumn, drawsDetails: true)
          HStack(spacing: 0) {
            Spacer()
              .frame(width: fillsColumn ? AgendaLayout.markerColumnWidth : AgendaLayout.markerSize)
            opensItem(Color.clear)
          }
        }
      }
    }
    .frame(height: AgendaLayout.rowHeight)
  }

  private func details(completed: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(item.title)
        .font(AgendaFont.medium(13))
        .foregroundStyle(palette.onSurface)
        .strikethrough(completed)
        .lineLimit(1)
      secondaryLine
        .font(AgendaFont.regular(11))
        .foregroundStyle(palette.muted)
        .lineLimit(1)
    }
  }

  private var secondaryLine: some View {
    HStack(spacing: 0) {
      if let dayPrefix = item.dayPrefix(today: today, days: days) {
        Text(dayPrefix)
          .layoutPriority(1)
        Text(verbatim: " · \(item.timeLabel)")
          .layoutPriority(2)
      } else {
        Text(item.timeLabel)
          .layoutPriority(2)
      }
      if showsClass, let className = item.className {
        Text(verbatim: " · \(className)")
      }
    }
  }

  private func checkboxToggle(fillsColumn: Bool, drawsDetails: Bool) -> some View {
    Toggle(isOn: item.completed, intent: BackgroundIntent(url: item.completionURL)) {}
      .toggleStyle(
        AgendaRowToggleStyle(
          hex: item.color,
          fillsColumn: fillsColumn,
          drawsDetails: drawsDetails,
          completedOpacity: palette.completedOpacity,
          details: details(completed:)))
      .accessibilityLabel(
        item.completed
          ? String(localized: "Mark \(item.title) not done", bundle: strings)
          : String(localized: "Complete \(item.title)", bundle: strings))
  }

  private func opensItem(_ content: some View) -> some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(([item.title] + item.secondaryParts(today: today, days: days)).joined(separator: ", "))
      .accessibilityValue(item.completed ? String(localized: "Completed", bundle: strings) : "")
      .linked(to: item.url, in: family)
  }
}

private struct AgendaMarkerColumn<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    content
      .frame(width: AgendaLayout.markerSize, height: AgendaLayout.markerSize)
      .frame(width: AgendaLayout.markerColumnWidth, height: AgendaLayout.rowHeight, alignment: .leading)
  }
}

private struct AgendaRowToggleStyle<Details: View>: ToggleStyle {
  let hex: String
  let fillsColumn: Bool
  let drawsDetails: Bool
  let completedOpacity: Double
  let details: (Bool) -> Details

  @ViewBuilder
  func makeBody(configuration: Configuration) -> some View {
    let checkbox = AgendaCheckbox(isOn: configuration.isOn, hex: hex)
    if drawsDetails {
      HStack(spacing: 0) {
        if fillsColumn {
          AgendaMarkerColumn { checkbox }
          details(configuration.isOn)
        } else {
          checkbox
            .frame(width: AgendaLayout.markerSize)
          details(configuration.isOn)
            .padding(.leading, AgendaLayout.markerColumnWidth - AgendaLayout.markerSize)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .opacity(configuration.isOn ? completedOpacity : 1)
    } else if fillsColumn {
      AgendaMarkerColumn { checkbox }
        .contentShape(Rectangle())
    } else {
      checkbox
        .frame(width: AgendaLayout.markerSize)
        .contentShape(Rectangle())
    }
  }
}

/// A checked box is filled in the class color. In the tinted modes (macOS desktop widgets behind other windows,
/// tinted and clear home screens) every color becomes the tint, so a fill would hide the checkmark; there the box
/// stays an outline and the checkmark takes the tint.
private struct AgendaCheckbox: View {
  let isOn: Bool
  let hex: String

  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.widgetRenderingMode) private var renderingMode

  var body: some View {
    let color = Color(hex: hex)
    let isFilled = isOn && renderingMode == .fullColor
    ZStack {
      RoundedRectangle(cornerRadius: 4, style: .continuous)
        .fill(isFilled ? color : .clear)
      RoundedRectangle(cornerRadius: 4, style: .continuous)
        .strokeBorder(color, lineWidth: 2)
      if isOn {
        Image(systemName: "checkmark")
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(isFilled ? ContrastingInk.color(onHex: hex, contrast: contrast) : color)
      }
    }
    .frame(width: 16, height: 16)
  }
}

private extension Image {
  /// Keeps the image's detail in grayscale in the tinted modes, where an image is otherwise drawn as a solid shape.
  @ViewBuilder
  func desaturatedWhenAccented() -> some View {
    if #available(iOS 18, *) {
      widgetAccentedRenderingMode(.desaturated)
    } else {
      self
    }
  }
}

private struct AgendaNote: View {
  let text: String
  let lineLimit: Int
  let palette: AgendaPalette

  var body: some View {
    Text(text)
      .font(AgendaFont.regular(11))
      .foregroundStyle(palette.muted)
      .lineLimit(lineLimit)
      .frame(minHeight: AgendaLayout.noteHeight, alignment: .leading)
  }
}

private extension WidgetFamily {
  var showsDetails: Bool { self != .systemSmall }
}

private extension View {
  /// Small widgets take one tap target, the widget URL; the others open each link.
  @ViewBuilder
  func linked(to url: URL, in family: WidgetFamily) -> some View {
    if family == .systemSmall {
      self
    } else {
      Link(destination: url) { self }
    }
  }
}

// MARK: - Lock screen

private struct AgendaRectangularView: View {
  let entry: AgendaEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch entry.state {
      case .missing:
        Text(verbatim: "Helium").font(.headline).widgetAccentable()
        Text(String(localized: "Open Helium to see what's due", bundle: entry.strings)).font(.caption)
      case .signedOut:
        Text(verbatim: "Helium").font(.headline).widgetAccentable()
        Text(String(localized: "Sign in to Helium", bundle: entry.strings)).font(.caption)
      case .loaded:
        if let content = entry.content,
          let group = content.groups.first(where: { $0.items.contains { !$0.completed } })
            ?? content.groups.first(where: \.isOverdue)
        {
          HStack(spacing: 3) {
            if group.isOverdue {
              Image(systemName: "exclamationmark.triangle.fill")
            }
            Text(group.title)
          }
          .font(.headline)
          .widgetAccentable()
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(group.title)
          if let item = group.isOverdue
            ? group.items.last(where: { !$0.completed })
            : group.items.first(where: { !$0.completed })
          {
            Text(item.title)
              .font(.body)
              .lineLimit(1)
            let more =
              content.groups.flatMap(\.items).filter { !$0.completed && $0.key != item.key }.count
              + content.olderOverdueCount
            Text(
              more > 0
                ? String(localized: "\(more) more", bundle: entry.strings)
                : item.secondaryLine(today: content.today, days: content.days))
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          } else if group.isOverdue && content.olderOverdueCount > 0 {
            Text(String(localized: "\(content.olderOverdueCount) overdue", bundle: entry.strings))
              .font(.body)
              .lineLimit(1)
          }
        } else {
          Label(String(localized: "All caught up", bundle: entry.strings), systemImage: "checkmark.circle")
            .font(.headline)
            .widgetAccentable()
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .widgetURL(entry.content == nil ? nil : AgendaLinks.planner)
  }
}

private struct AgendaInlineView: View {
  let entry: AgendaEntry

  var body: some View {
    Text(summary)
      .widgetURL(entry.content == nil ? nil : AgendaLinks.planner)
  }

  private var summary: String {
    switch entry.state {
    case .missing: return String(localized: "Open Helium", bundle: entry.strings)
    case .signedOut: return String(localized: "Sign in to Helium", bundle: entry.strings)
    case .loaded:
      guard let content = entry.content else { return String(localized: "All caught up", bundle: entry.strings) }
      if content.overdueCount > 0 { return String(localized: "\(content.overdueCount) overdue", bundle: entry.strings) }
      for group in content.groups {
        let due = group.items.filter { !$0.completed }.count
        if due > 0 { return String(localized: "\(group.title) · \(due) due", bundle: entry.strings) }
      }
      return String(localized: "All caught up", bundle: entry.strings)
    }
  }
}
