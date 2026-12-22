import Flutter
import UIKit

/// On a Mac, UIKit takes a right-click in the iPad app as a secondary-button
/// touch but never delivers it to a view, so Flutter sees no right-click
/// (flutter/flutter#183094). This hands those touches to the Flutter view
/// controller of their window, unless a native screen is showing over it.
/// UIKit doesn't also get them: it would open the Mac's own text menu over the
/// field, which takes the click from Flutter's menu.
///
/// Flutter asks for its system menu at the text view's corner and relies on
/// the selection to place it, which a Mac ignores, so the menu opened at the
/// field's top left. This opens it at the right-click, as a Mac app does, or
/// below the selection when no right-click opened it.
///
/// It replaces `UIApplication.sendEvent(_:)` and
/// `UIEditMenuInteraction.presentEditMenu(with:)`, which still run afterward
/// for every event and menu it doesn't take.
enum MacSecondaryClick {
  private typealias SendEvent = @convention(c) (UIApplication, Selector, UIEvent) -> Void

  private static var secondaryTouches = Set<UITouch>()
  private static var lastClick: (window: ObjectIdentifier, location: CGPoint)?

  static func install() {
    guard ProcessInfo.processInfo.isiOSAppOnMac else { return }
    forwardSecondaryTouches()
    if #available(iOS 16.0, *) {
      openMenusAtClick()
    }
  }

  private static func forwardSecondaryTouches() {
    let selector = #selector(UIApplication.sendEvent(_:))
    guard let method = class_getInstanceMethod(UIApplication.self, selector) else { return }

    let original = unsafeBitCast(method_getImplementation(method), to: SendEvent.self)
    let forward: @convention(block) (UIApplication, UIEvent) -> Void = { application, event in
      guard !deliverSecondaryTouches(of: event) else { return }
      original(application, selector, event)
    }
    method_setImplementation(method, imp_implementationWithBlock(forward))
  }

  @available(iOS 16.0, *)
  private static func openMenusAtClick() {
    typealias PresentEditMenu = @convention(c) (UIEditMenuInteraction, Selector, UIEditMenuConfiguration) -> Void
    let selector = #selector(UIEditMenuInteraction.presentEditMenu(with:))
    guard let method = class_getInstanceMethod(UIEditMenuInteraction.self, selector) else { return }

    let original = unsafeBitCast(method_getImplementation(method), to: PresentEditMenu.self)
    let present: @convention(block) (UIEditMenuInteraction, UIEditMenuConfiguration) -> Void = {
      interaction, configuration in
      original(interaction, selector, placing(configuration, for: interaction))
    }
    method_setImplementation(method, imp_implementationWithBlock(present))
  }

  private static func deliverSecondaryTouches(of event: UIEvent) -> Bool {
    guard event.type == .touches, let touches = event.allTouches else { return false }
    let isSecondary = event.buttonMask.contains(.secondary)
    var delivered = false
    for touch in touches {
      if touch.phase == .began, let window = touch.window {
        lastClick = isSecondary ? (ObjectIdentifier(window), touch.location(in: nil)) : nil
      }
      guard let controller = touch.window?.rootViewController as? FlutterViewController,
        controller.presentedViewController == nil
      else { continue }
      switch touch.phase {
      case .began where isSecondary:
        secondaryTouches.insert(touch)
        controller.touchesBegan([touch], with: event)
      case .moved where secondaryTouches.contains(touch):
        controller.touchesMoved([touch], with: event)
      case .ended where secondaryTouches.remove(touch) != nil:
        controller.touchesEnded([touch], with: event)
      case .cancelled where secondaryTouches.remove(touch) != nil:
        controller.touchesCancelled([touch], with: event)
      default:
        continue
      }
      delivered = true
    }
    return delivered
  }

  @available(iOS 16.0, *)
  private static func placing(
    _ configuration: UIEditMenuConfiguration, for interaction: UIEditMenuInteraction
  ) -> UIEditMenuConfiguration {
    guard configuration.sourcePoint == .zero, let view = interaction.view, let window = view.window else {
      return configuration
    }
    let location: CGPoint
    if let click = lastClick, click.window == ObjectIdentifier(window) {
      location = view.convert(click.location, from: nil)
    } else if let selection = interaction.delegate?.editMenuInteraction?(interaction, targetRectFor: configuration) {
      location = CGPoint(x: selection.minX, y: selection.maxY)
    } else {
      return configuration
    }
    let placed = UIEditMenuConfiguration(identifier: configuration.identifier, sourcePoint: location)
    placed.preferredArrowDirection = configuration.preferredArrowDirection
    return placed
  }
}
