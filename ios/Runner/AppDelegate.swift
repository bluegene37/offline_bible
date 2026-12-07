import Flutter
import UIKit
// Gene - Dec, 3, 2026: Add WidgetKit reload and deep-link handling for VerseWidgetExtension
// Gene - Dec, 8, 2026: pause iOS WidgetKit channel and deep links until widget is ready
// import WidgetKit
//
// // Gene - Dec, 3, 2026: Bridge scene URL launches and widget taps into Flutter
// @available(iOS 13.0, *)
// private final class WidgetLifecycleBridge: NSObject, FlutterSceneLifeCycleDelegate {
//   var pendingRoute: [String: Any]?
//   weak var channel: FlutterMethodChannel?
//   var didConsumeInitialRoute = false
//
//   static func parseWidgetURL(_ url: URL) -> [String: Any]? {
//     guard url.scheme?.lowercased() == "offlinebible",
//           url.host?.lowercased() == "verse",
//           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
//           let items = components.queryItems else {
//       return nil
//     }
//
//     var book = ""
//     var chapter = 0
//     var verse = 0
//     for item in items {
//       switch item.name {
//       case "book":
//         book = (item.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
//       case "chapter":
//         chapter = Int(item.value ?? "") ?? 0
//       case "verse":
//         verse = Int(item.value ?? "") ?? 0
//       default:
//         break
//       }
//     }
//
//     guard !book.isEmpty, chapter > 0, verse > 0 else {
//       return nil
//     }
//     return ["book": book, "chapter": chapter, "verse": verse]
//   }
//
//   @discardableResult
//   func handle(url: URL) -> Bool {
//     guard let route = Self.parseWidgetURL(url) else {
//       return false
//     }
//     if didConsumeInitialRoute, let channel = channel {
//       channel.invokeMethod("onWidgetTap", arguments: route)
//     } else {
//       pendingRoute = route
//     }
//     return true
//   }
//
//   func scene(
//     _ scene: UIScene,
//     willConnectTo session: UISceneSession,
//     options connectionOptions: UIScene.ConnectionOptions?
//   ) -> Bool {
//     var handled = false
//     for context in connectionOptions?.urlContexts ?? [] {
//       if handle(url: context.url) {
//         handled = true
//       }
//     }
//     return handled
//   }
//
//   func scene(
//     _ scene: UIScene,
//     openURLContexts URLContexts: Set<UIOpenURLContext>
//   ) -> Bool {
//     var handled = false
//     for context in URLContexts {
//       if handle(url: context.url) {
//         handled = true
//       }
//     }
//     return handled
//   }
// }

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Gene - Dec, 8, 2026: pause iOS widget constants and properties while widget is disabled
  // private static let widgetAppGroupId = "group.dev.genexis.offlinebible"
  // private static let widgetPayloadKey = "votd_payload_json"
  // private static let widgetKind = "VerseOfTheDayWidget"

  // Gene - Nov, 27, 2026: Retain method channel for iOS storage backup exclusion
  private var storageChannel: FlutterMethodChannel?
  // Gene - Dec, 3, 2026: Retain widget channel and scene lifecycle bridge
  // private var widgetChannel: FlutterMethodChannel?
  // private lazy var widgetBridge = WidgetLifecycleBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // Gene - Dec, 8, 2026: disable widget URL launch handling until widget is ready
  // override func application(
  //   _ app: UIApplication,
  //   open url: URL,
  //   options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  // ) -> Bool {
  //   if widgetBridge.handle(url: url) {
  //     return true
  //   }
  //   return super.application(app, open: url, options: options)
  // }

  // Gene - Nov, 27, 2026: Register iCloud backup exclusion method channel alongside plugin registration
  // func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
  //   GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  // }
  // Gene - Dec, 3, 2026: Register widget sync channel and UIScene deep-link delegate
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "dev.genexis.offlinebible/storage",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludeFromBackup" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any],
            let path = args["path"] as? String,
            !path.isEmpty else {
        result(
          FlutterError(code: "INVALID_ARGS", message: "Missing path", details: nil)
        )
        return
      }
      do {
        var url = URL(fileURLWithPath: path)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try url.setResourceValues(resourceValues)
        result(true)
      } catch {
        result(
          FlutterError(
            code: "BACKUP_EXCLUSION_FAILED",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
    storageChannel = channel

    // Gene - Dec, 8, 2026: pause widget channel and scene delegate registration until widget is ready
    // widgetBridge.channel = nil
    // engineBridge.pluginRegistry
    //   .registrar(forPlugin: "OfflineBibleWidgetBridge")?
    //   .addSceneDelegate(widgetBridge)
    //
    // let wChannel = FlutterMethodChannel(
    //   name: "dev.genexis.offlinebible/widget",
    //   binaryMessenger: engineBridge.applicationRegistrar.messenger()
    // )
    // widgetBridge.channel = wChannel
    // wChannel.setMethodCallHandler { [weak self] call, result in
    //   switch call.method {
    //   case "syncWidgetData":
    //     guard let args = call.arguments as? [String: Any],
    //           let payload = args["payload"] as? String,
    //           !payload.isEmpty,
    //           let defaults = UserDefaults(suiteName: Self.widgetAppGroupId) else {
    //       result(false)
    //       return
    //     }
    //     defaults.set(payload, forKey: Self.widgetPayloadKey)
    //     WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
    //     WidgetCenter.shared.reloadAllTimelines()
    //     result(true)
    //
    //   case "getInitialWidgetRoute":
    //     guard let bridge = self?.widgetBridge else {
    //       result(nil)
    //       return
    //     }
    //     bridge.didConsumeInitialRoute = true
    //     let route = bridge.pendingRoute
    //     bridge.pendingRoute = nil
    //     result(route)
    //
    //   default:
    //     result(FlutterMethodNotImplemented)
    //   }
    // }
    // widgetChannel = wChannel
  }
}
