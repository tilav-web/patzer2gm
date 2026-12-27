import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UIDevice.current.isBatteryMonitoringEnabled = true
    BackgroundChannel.shared.register()
    UNUserNotificationCenter.current().delegate = NewsChannel.shared
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    _ = VideoChannel(messenger: engineBridge.applicationRegistrar.messenger())
    FlutterMethodChannel(
      name: "patzer2gm/device",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      switch call.method {
      case "status":
        result(AppDelegate.deviceStatus())
      case "keepScreenOn":
        UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    BackgroundChannel.shared.attach(engineBridge.applicationRegistrar.messenger())
    NewsChannel.shared.attach(engineBridge.applicationRegistrar.messenger())
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    NewsChannel.shared.onToken(deviceToken.map { String(format: "%02x", $0) }.joined())
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    NSLog("Bildirishnoma tokeni olinmadi: \(error)")
    NewsChannel.shared.onToken(nil)
  }

  private static func deviceStatus() -> [String: Any] {
    let device = UIDevice.current
    var status: [String: Any] = [
      "charging": device.batteryState == .charging || device.batteryState == .full,
      "memoryBytes": Int(ProcessInfo.processInfo.physicalMemory),
    ]
    // Simulyatorda -1.
    if device.batteryLevel >= 0 {
      status["battery"] = Int((device.batteryLevel * 100).rounded())
    }
    let home = URL(fileURLWithPath: NSHomeDirectory())
    if let free = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      .volumeAvailableCapacityForImportantUsage
    {
      status["freeBytes"] = Int(free)
    }
    return status
  }
}
