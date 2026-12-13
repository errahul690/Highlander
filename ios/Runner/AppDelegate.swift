import FirebaseCore
import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  var platformBridge: HighlandersPlatformBridge?
  private var notificationEngines: [String: FlutterEngine] = [:]
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if FirebaseApp.app() == nil {
      FirebaseApp.configure()
    }
    // Preserve Flutter forwarding for local notifications. Messaging recognises
    // FlutterAppDelegate and keeps this delegate to avoid forwarding loops.
    UNUserNotificationCenter.current().delegate = self
    // UIScene registers plugins later; initialise the Messaging delegate hook
    // before didFinishLaunching returns, as required by Messaging 17+.
    FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    application.registerForRemoteNotifications()
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    platformBridge = HighlandersPlatformBridge(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    guard Thread.isMainThread else {
      DispatchQueue.main.async {
        self.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
      }
      return
    }
    // Local alerts belong to flutter_local_notifications; only intercept APNs
    // action responses carrying the server's chat payload.
    guard response.notification.request.trigger is UNPushNotificationTrigger,
          ["reply", "read"].contains(response.actionIdentifier),
          let payload = response.notification.request.content.userInfo["payload"] as? String else {
      super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
      return
    }
    let identifier = UUID().uuidString
    let engine = FlutterEngine(name: "notification-\(identifier)", project: nil, allowHeadlessExecution: true)
    notificationEngines[identifier] = engine
    guard engine.run(
      withEntrypoint: "notificationActionEntryPoint",
      libraryURI: "package:Highlanders/core/notifications/chat_notifications.dart"
    ) else {
      notificationEngines.removeValue(forKey: identifier)
      engine.destroyContext()
      completionHandler()
      return
    }
    GeneratedPluginRegistrant.register(with: engine)
    let channel = FlutterMethodChannel(name: "highlanders/notification_actions", binaryMessenger: engine.binaryMessenger)
    var finished = false
    var timeout: DispatchWorkItem?
    let finish: () -> Void = { [weak self] in
      guard !finished else { return }
      finished = true
      timeout?.cancel()
      timeout = nil
      channel.setMethodCallHandler(nil)
      self?.notificationEngines.removeValue(forKey: identifier)
      engine.destroyContext()
      completionHandler()
    }
    timeout = DispatchWorkItem(block: finish)
    channel.setMethodCallHandler { call, result in
      guard call.method == "ready" else { result(FlutterMethodNotImplemented); return }
      result(nil)
      channel.invokeMethod("handle", arguments: [
        "action": response.actionIdentifier,
        "payload": payload,
        "input": (response as? UNTextInputNotificationResponse)?.userText ?? "",
      ]) { result in
        if result as? Bool == true {
          center.removeDeliveredNotifications(withIdentifiers: [response.notification.request.identifier])
        }
        finish()
      }
    }
    if let timeout = timeout {
      DispatchQueue.main.asyncAfter(deadline: .now() + 25, execute: timeout)
    }
  }
}
