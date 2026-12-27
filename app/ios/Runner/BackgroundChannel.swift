import BackgroundTasks
import Flutter
import UIKit
import UserNotifications

/// Ilovadan chiqilganda ham tahlilni davom ettiradi.
///
/// iOS 26 dan boshlab tizimning o'zi borishini Dynamic Island'da va qulflangan
/// ekranda ko'rsatadi. Eskilarida ilovaga yarim daqiqacha beriladi: ulgurmasa,
/// tahlil to'xtatiladi, hisoblangani saqlanadi va bildirishnoma chiqadi.
final class BackgroundChannel {
  static let shared = BackgroundChannel()

  private struct Work {
    let title: String
    let text: String
    /// 0...1000
    let progress: Int64
    let seconds: Int
    let pausedTitle: String
    let pausedText: String
  }

  /// `Info.plist` dagi `BGTaskSchedulerPermittedIdentifiers` bilan bir xil.
  private static let taskId = "com.patzer2gm.app.analysis"
  private static let noteId = "analysis"

  /// Bundan qisqasi chiqib ketilganda beriladigan vaqtga sig'adi.
  private static let shortWork = 20
  private static let graceSeconds = 20.0
  private static let saveSeconds = 3.0

  private var channel: FlutterMethodChannel?
  private var work: Work?
  private var task: BGTask?
  /// Joriy ish uchun tizimdan so'ralgan. Bitta ishga bir marta so'raladi.
  private var isRequested = false
  private var extraTime = UIBackgroundTaskIdentifier.invalid
  private var pauseTimer: Timer?

  /// Ilova ishga tushib bo'lguncha chaqirilishi shart.
  func register() {
    BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskId, using: .main) { task in
      self.run(task)
    }
    let center = NotificationCenter.default
    center.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { _ in self.onLeave() }
    center.addObserver(
      forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
    ) { _ in self.onReturn() }
  }

  func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "patzer2gm/background", binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { call, result in
      let values = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "load":
        if #available(iOS 26.0, *) { result(true) } else { result(false) }
        return
      case "ask":
        self.askPermission()
      case "show":
        self.show(
          Work(
            title: values["title"] as? String ?? "",
            text: values["text"] as? String ?? "",
            progress: Int64(values["progress"] as? Int ?? 0),
            seconds: values["seconds"] as? Int ?? 0,
            pausedTitle: values["pausedTitle"] as? String ?? "",
            pausedText: values["pausedText"] as? String ?? ""
          ))
      case "end":
        self.end(
          title: values["title"] as? String,
          text: values["text"] as? String ?? "",
          done: values["done"] as? Bool ?? false
        )
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
  }

  /// Yangi iOS'da borishini tizim ko'rsatadi, bildirishnoma kerak emas.
  private func askPermission() {
    if #available(iOS 26.0, *) { return }
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
  }

  private var isInBackground: Bool { UIApplication.shared.applicationState == .background }

  private func show(_ work: Work) {
    let old = self.work
    self.work = work
    guard #available(iOS 26.0, *) else { return }
    if let task = task as? BGContinuedProcessingTask {
      task.progress.completedUnitCount = work.progress
      // Bir xil matn qayta yuborilsa, tizim oynani katta ushlab turishi mumkin.
      if work.title != old?.title || work.text != old?.text {
        task.updateTitle(work.title, subtitle: work.text)
      }
      return
    }
    // Tizim buni faqat ilova ochiqligida qabul qiladi.
    guard !isRequested, work.seconds >= Self.shortWork, !isInBackground else { return }
    isRequested = true
    let request = BGContinuedProcessingTaskRequest(
      identifier: Self.taskId, title: work.title, subtitle: work.text)
    // Navbatda kutib, tahlil tugagach boshlanmasin.
    request.strategy = .fail
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      NSLog("Fon vazifasi boshlanmadi: \(error)")
    }
  }

  private func run(_ task: BGTask) {
    guard let work, #available(iOS 26.0, *), let continued = task as? BGContinuedProcessingTask
    else {
      task.setTaskCompleted(success: true)
      return
    }
    self.task = task
    continued.progress.totalUnitCount = 1000
    continued.progress.completedUnitCount = work.progress
    // So'rov yuborilgandan beri matn o'zgargan bo'lishi mumkin.
    if continued.title != work.title || continued.subtitle != work.text {
      continued.updateTitle(work.title, subtitle: work.text)
    }
    task.expirationHandler = {
      DispatchQueue.main.async { self.onExpired(task) }
    }
    // Vazifa chiqib ketilgandan keyin boshlandi.
    pauseTimer?.invalidate()
  }

  /// Foydalanuvchi to'xtatdi yoki tizimga resurs yetmadi.
  private func onExpired(_ expired: BGTask) {
    guard let task, task === expired else { return }
    let isOpen = UIApplication.shared.applicationState == .active
    if !isOpen { takeExtraTime() }
    task.setTaskCompleted(success: false)
    self.task = nil
    // Ilova ochiq bo'lsa, tahlil shusiz ham davom etadi.
    if !isOpen { channel?.invokeMethod("stop", arguments: nil) }
  }

  private func end(title: String?, text: String, done: Bool) {
    work = nil
    isRequested = false
    pauseTimer?.invalidate()
    // Oxirgi natija diskka yozilib ulgursin.
    takeExtraTime()
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.saveSeconds) {
      if self.work == nil { self.releaseExtraTime() }
    }
    if #available(iOS 26.0, *), let task = task as? BGContinuedProcessingTask {
      if done { task.progress.completedUnitCount = task.progress.totalUnitCount }
      if let title { task.updateTitle(title, subtitle: text) }
      task.setTaskCompleted(success: done)
    }
    task = nil
    if let title, isInBackground { note(title, text) }
  }

  private func onLeave() {
    guard work != nil, task == nil else { return }
    takeExtraTime()
    pauseTimer?.invalidate()
    pauseTimer = Timer.scheduledTimer(withTimeInterval: Self.graceSeconds, repeats: false) { _ in
      guard let work = self.work, self.task == nil else { return }
      self.note(work.pausedTitle, work.pausedText)
      self.channel?.invokeMethod("stop", arguments: nil)
    }
  }

  private func onReturn() {
    pauseTimer?.invalidate()
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.noteId])
    if work != nil { releaseExtraTime() }
  }

  private func takeExtraTime() {
    guard extraTime == .invalid else { return }
    extraTime = UIApplication.shared.beginBackgroundTask { self.releaseExtraTime() }
  }

  private func releaseExtraTime() {
    guard extraTime != .invalid else { return }
    UIApplication.shared.endBackgroundTask(extraTime)
    extraTime = .invalid
  }

  /// Ruxsat berilmagan bo'lsa, tizim ko'rsatmaydi.
  private func note(_ title: String, _ text: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = text
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: Self.noteId, content: content, trigger: nil))
  }
}
