import AppIntents
import Foundation

#if !WIDGET_EXTENSION
  import Flutter
  import home_widget
#endif

/// The Agenda widget's checkbox. It runs in the app: it toggles the row's stored state, which the system already shows,
/// marks it pending until its save settles, and hands the new state to the Dart interactivity callback, which settles
/// rapid taps and saves. The toggle reads the stored state, since the intent's URL carries only the row's key. It
/// returns once the callback does, so the timeline reload that follows draws the saved state. The widget extension
/// only needs the type to build the toggle.
@available(iOS 17, *)
struct BackgroundIntent: AppIntent {
  static var title: LocalizedStringResource = "Complete assignment"
  static var isDiscoverable = false

  @Parameter(title: "Widget URL")
  var url: URL?

  init() {}

  init(url: URL) {
    self.url = url
  }

  func perform() async throws -> some IntentResult {
    #if !WIDGET_EXTENSION
      guard let url, await HeadlessWidgetEngine.prepare(),
        let toggledURL = try await AgendaSnapshotEditor.toggleCompleted(from: url)
      else { return .result() }
      await HomeWidgetBackgroundWorker.run(url: toggledURL, appGroup: HeliumAppGroup.id)
    #endif
    return .result()
  }
}

@available(iOS 17, *)
@available(iOSApplicationExtension, unavailable)
extension BackgroundIntent: ForegroundContinuableIntent {}

#if !WIDGET_EXTENSION
  /// home_widget only starts its headless engine when Dart registers the callback, which needs a scene. A tap that
  /// launches the app in the background starts it from the handles saved on an earlier launch; false when there are
  /// none.
  @available(iOS 17, *)
  @MainActor
  private enum HeadlessWidgetEngine {
    private static let dispatcherKey = "home_widget.internal.background.dispatcher"
    private static let callbackKey = "home_widget.internal.background.callback"
    private static var started = false

    static func prepare() -> Bool {
      if started || AppDelegate.hasStartedFlutterEngine { return true }

      let defaults = UserDefaults(suiteName: HeliumAppGroup.id)
      guard let dispatcher = defaults?.object(forKey: dispatcherKey) as? Int64,
        let callback = defaults?.object(forKey: callbackKey) as? Int64
      else { return false }

      started = true
      let plugin = HomeWidgetPlugin()
      plugin.handle(FlutterMethodCall(methodName: "setAppGroupId", arguments: ["groupId": HeliumAppGroup.id])) { _ in }
      plugin.handle(
        FlutterMethodCall(methodName: "registerBackgroundCallback", arguments: [dispatcher, callback])
      ) { _ in }
      return true
    }
  }

  @MainActor
  private enum AgendaSnapshotEditor {
    static func toggleCompleted(from url: URL) throws -> URL? {
      var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
      let key = components.queryItems!.first { $0.name == HeliumWidgetLinks.completeKeyParameter }!.value!

      let defaults = UserDefaults(suiteName: HeliumAppGroup.id)!
      guard let json = defaults.string(forKey: HeliumAppGroup.agendaSnapshotKey) else { return nil }
      var snapshot = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
      var items = snapshot["items"] as! [[String: Any]]
      guard let index = items.firstIndex(where: { $0["key"] as? String == key }) else { return nil }
      let wasCompleted = items[index]["completed"] as! Bool
      if wasCompleted && items[index]["repeating"] as! Bool { return nil }

      items[index]["completed"] = !wasCompleted
      items[index]["completionPendingSince"] = Int64(Date().timeIntervalSince1970 * 1000)
      snapshot["items"] = items
      let data = try JSONSerialization.data(withJSONObject: snapshot)
      defaults.set(String(decoding: data, as: UTF8.self), forKey: HeliumAppGroup.agendaSnapshotKey)

      components.queryItems = [
        URLQueryItem(name: HeliumWidgetLinks.completeKeyParameter, value: key),
        URLQueryItem(name: HeliumWidgetLinks.completeCompletedParameter, value: String(!wasCompleted)),
      ]
      return components.url!
    }
  }
#endif
