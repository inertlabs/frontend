import Foundation

/// What the app last wrote for the widget (contract v1, `AgendaWidgetService` in the app).
struct AgendaSnapshot: Decodable {
  let version: Int
  let signedIn: Bool
  let language: String?
  let generatedAt: Date
  let timeZone: String
  let olderOverdueCount: Int
  let days: [String: AgendaDay]
  let items: [AgendaItem]
}

/// A day's names as the app formats them, keyed by its `yyyy-MM-dd` day string.
struct AgendaDay: Decodable {
  let weekday: String
  let date: String
}

struct AgendaItem: Decodable, Identifiable {
  let key: String
  let title: String
  let start: Date
  let day: String
  let timeLabel: String
  let className: String?
  let color: String
  let completed: Bool
  let url: URL
  var completionPendingSince: Int64? = nil

  var id: String { key }

  /// Overdue and not done, or checked off from the widget while its save is still pending.
  func isShownOverdue(today: String) -> Bool {
    day < today && (!completed || completionPendingSince != nil)
  }

  func dayPrefix(today: String, days: [String: AgendaDay]) -> String? {
    day < today ? days[day]!.date : nil
  }

  /// The time and class, led by the day for an assignment overdue from an earlier day.
  func secondaryParts(today: String, days: [String: AgendaDay]) -> [String] {
    [dayPrefix(today: today, days: days), timeLabel, className].compactMap { $0 }
  }

  func secondaryLine(today: String, days: [String: AgendaDay]) -> String {
    secondaryParts(today: today, days: days).joined(separator: " · ")
  }

  var completionURL: URL {
    var components = URLComponents()
    components.scheme = AgendaLinks.scheme
    components.host = HeliumWidgetLinks.completeHost
    components.queryItems = [URLQueryItem(name: HeliumWidgetLinks.completeKeyParameter, value: key)]
    return components.url!
  }
}

enum AgendaLinks {
  static let scheme = HeliumWidgetLinks.scheme
  static let planner = URL(string: "\(scheme)://open/planner")!
  static let overdueTodos = URL(string: "\(scheme)://open/planner?view=todos&status=overdue")!
}

enum AgendaState {
  case missing
  case signedOut(language: String?)
  case loaded(AgendaSnapshot)

  var strings: Bundle {
    switch self {
    case .missing: return .main
    case .signedOut(let language): return AgendaStrings.bundle(for: language)
    case .loaded(let snapshot): return AgendaStrings.bundle(for: snapshot.language)
    }
  }
}

enum AgendaStrings {
  static func bundle(for language: String?) -> Bundle {
    guard let language else { return .main }
    return lproj(language) ?? lproj("en") ?? .main
  }

  private static func lproj(_ language: String) -> Bundle? {
    Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
  }
}

enum AgendaStore {
  static func load() -> AgendaState {
    guard let json = UserDefaults(suiteName: HeliumAppGroup.id)?.string(forKey: HeliumAppGroup.agendaSnapshotKey),
      let snapshot = decode(json),
      snapshot.version == HeliumAppGroup.agendaSnapshotVersion
    else { return .missing }
    return snapshot.signedIn ? .loaded(snapshot) : .signedOut(language: snapshot.language)
  }

  private static func decode(_ json: String) -> AgendaSnapshot? {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let container = try decoder.singleValueContainer()
      let value = try container.decode(String.self)
      guard let date = parseDate(value) else {
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an ISO 8601 date: \(value)")
      }
      return date
    }
    do {
      return try decoder.decode(AgendaSnapshot.self, from: Data(json.utf8))
    } catch {
      NSLog("Couldn't read the agenda snapshot: \(error)")
      return nil
    }
  }

  private static func parseDate(_ value: String) -> Date? {
    let toMilliseconds = value.replacingOccurrences(
      of: #"(\.\d{3})\d+"#, with: "$1", options: .regularExpression)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: toMilliseconds)
  }
}
