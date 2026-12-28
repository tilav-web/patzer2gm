import Flutter
import UIKit
import UserNotifications

/// Yangiliklar bildirishnomasi: token olish va bosilganini bilish.
final class NewsChannel: NSObject, UNUserNotificationCenterDelegate {
  static let shared = NewsChannel()

  private var channel: FlutterMethodChannel?
  private var waiting: FlutterResult?
  /// Ilovani bildirishnoma ochdi, Dart esa hali tayyor emas edi.
  private var launchPost: String?
  private var isReady = false

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "patzer2gm/news", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "launch":
        self.isReady = true
        result(self.launchPost)
      case "register":
        self.register(result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Token ruxsatsiz ham beriladi: foydalanuvchi keyin sozlamalardan yoqsa,
  /// bildirishnomalar darhol kela boshlaydi.
  private func register(_ result: @escaping FlutterResult) {
    waiting?(nil)
    waiting = result
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
      DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
    }
  }

  func onToken(_ token: String?) {
    waiting?(token)
    waiting = nil
  }

  /// Ilova ochiq turganda ham ko'rsatiladi. Tahlilning o'z xabarlari esa faqat
  /// ilovadan chiqilganda kerak.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard Self.post(of: notification) != nil else { return completionHandler([]) }
    channel?.invokeMethod("arrived", arguments: nil)
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if let post = Self.post(of: response.notification) {
      if isReady {
        channel?.invokeMethod("open", arguments: post)
      } else {
        launchPost = post
      }
    }
    completionHandler()
  }

  /// Server xabarga post raqamini qo'shadi.
  private static func post(of notification: UNNotification) -> String? {
    notification.request.content.userInfo["post"] as? String
  }
}
