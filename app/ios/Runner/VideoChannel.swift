import Flutter
import Photos
import UIKit

/// Video yasash, ulashish va galereyaga saqlash.
final class VideoChannel {
  /// Kodlash ekranni to'xtatmasin.
  private let worker = DispatchQueue(label: "patzer2gm.video", qos: .userInitiated)
  private var encoder: VideoEncoder?

  init(messenger: FlutterBinaryMessenger) {
    // Kanal shu obyektni o'zida ushlab turadi.
    FlutterMethodChannel(name: "patzer2gm/video", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in self.handle(call, result) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "start", "frame", "finish", "cancel":
      worker.async {
        let answer = Result { try autoreleasepool { try self.encode(call) } }
        DispatchQueue.main.async {
          switch answer {
          case .success: result(nil)
          case .failure(let error): result(Self.failure(error))
          }
        }
      }
    case "share":
      share(URL(fileURLWithPath: call.arguments as! String), result)
    case "save":
      save(URL(fileURLWithPath: call.arguments as! String), result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func encode(_ call: FlutterMethodCall) throws {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "start":
      encoder?.cancel()
      encoder = nil
      guard let path = arguments["path"] as? String,
        let width = arguments["width"] as? Int,
        let height = arguments["height"] as? Int,
        let fps = arguments["fps"] as? Int,
        let soundRate = arguments["soundRate"] as? Int
      else { throw VideoError("Video sozlamasi to'liq emas") }
      encoder = try VideoEncoder(
        path: path, width: width, height: height, fps: fps,
        sound: (arguments["sound"] as? FlutterStandardTypedData)?.data, soundRate: soundRate)
    case "frame":
      guard let encoder, let rgba = arguments["rgba"] as? FlutterStandardTypedData,
        let times = arguments["repeat"] as? Int
      else { throw VideoError("Kadr kutilmagan edi") }
      try encoder.add(rgba.data, times: times)
    case "finish":
      guard let encoder else { throw VideoError("Video boshlanmagan") }
      // Xato bo'lsa, keyingi "cancel" yarim faylni o'chiradi.
      try encoder.finish()
      self.encoder = nil
    default:
      encoder?.cancel()
      encoder = nil
    }
  }

  private func share(_ file: URL, _ result: @escaping FlutterResult) {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    guard var top = window?.rootViewController else {
      result(Self.failure(VideoError("Oyna topilmadi")))
      return
    }
    while let next = top.presentedViewController { top = next }
    let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
    // iPad'da oyna biror joyga bog'lanmasa, ilova yiqiladi.
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = CGRect(
        x: top.view.bounds.midX, y: top.view.bounds.maxY - 80, width: 0, height: 0)
    }
    top.present(sheet, animated: true) { result(nil) }
  }

  /// Ruxsat berilmasa `false`.
  private func save(_ file: URL, _ result: @escaping FlutterResult) {
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async { result(false) }
        return
      }
      PHPhotoLibrary.shared().performChanges {
        PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: file, options: nil)
      } completionHandler: { saved, error in
        DispatchQueue.main.async {
          if saved {
            result(true)
          } else {
            result(Self.failure(error ?? VideoError("Galereyaga yozilmadi")))
          }
        }
      }
    }
  }

  private static func failure(_ error: Error) -> FlutterError {
    FlutterError(code: "video", message: error.localizedDescription, details: nil)
  }
}
