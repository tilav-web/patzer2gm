import AVFoundation
import Accelerate

struct VideoError: LocalizedError {
  let errorDescription: String?

  init(_ message: String) { errorDescription = message }
}

/// RGBA kadrlardan H.264 MP4 yasaydi. Barcha chaqiruvlar bitta navbatda.
final class VideoEncoder {
  private let url: URL
  private let width: Int
  private let height: Int
  private let fps: Int
  private let writer: AVAssetWriter
  private let video: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private let sound: SoundTrack?
  private var frames = 0

  /// [sound]: bir kanalli 16 bitli PCM, soniyasiga [soundRate].
  init(path: String, width: Int, height: Int, fps: Int, sound: Data?, soundRate: Int) throws {
    url = URL(fileURLWithPath: path)
    self.width = width
    self.height = height
    self.fps = fps
    // Fayl bor bo'lsa, AVAssetWriter yozishni boshlamaydi.
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    self.writer = writer
    writer.shouldOptimizeForNetworkUse = true

    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
      ],
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: width * height * 4,
        AVVideoExpectedSourceFrameRateKey: fps,
        AVVideoMaxKeyFrameIntervalKey: fps * 2,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
      ],
    ]
    guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
      throw VideoError("Video sozlamasi qabul qilinmadi")
    }
    video = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    video.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: video,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
      ])
    guard writer.canAdd(video) else { throw VideoError("Video yo'li qo'shilmadi") }
    writer.add(video)
    self.sound = try sound.map { try SoundTrack(pcm: $0, rate: soundRate, writer: writer) }

    guard writer.startWriting() else {
      throw writer.error ?? VideoError("Yozish boshlanmadi")
    }
    writer.startSession(atSourceTime: .zero)
  }

  func add(_ rgba: Data, times: Int) throws {
    let buffer = try pixels(rgba)
    for _ in 0..<times {
      try wait(for: video)
      guard adaptor.append(buffer, withPresentationTime: time(frames)) else {
        throw writer.error ?? VideoError("Kadr yozilmadi")
      }
      frames += 1
    }
  }

  func finish() throws {
    video.markAsFinished()
    if let sound {
      while !sound.isDone {
        try wait(for: sound.input)
        try sound.writeNext()
      }
      sound.input.markAsFinished()
    }
    writer.endSession(atSourceTime: time(frames))
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else {
      throw writer.error ?? VideoError("Video tugallanmadi")
    }
  }

  /// Yarim faylni ham o'chiradi.
  func cancel() {
    if writer.status == .writing { writer.cancelWriting() }
    try? FileManager.default.removeItem(at: url)
  }

  private func time(_ frame: Int) -> CMTime {
    CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps))
  }

  /// Yozuvchi [input] ga joy bo'shatguncha kutadi. U ovoz va videoni
  /// yonma-yon yozadi: ovoz orqada qolsa, videoni qabul qilmay turadi.
  private func wait(for input: AVAssetWriterInput) throws {
    let deadline = Date().addingTimeInterval(10)
    while true {
      guard writer.status == .writing else {
        throw writer.error ?? VideoError("Yozish to'xtadi")
      }
      if let sound, input !== sound.input {
        let limit = time(frames + fps)
        while !sound.isDone, sound.time <= limit, sound.input.isReadyForMoreMediaData {
          try sound.writeNext()
        }
      }
      if input.isReadyForMoreMediaData { return }
      guard Date() < deadline else { throw VideoError("Kodlovchi javob bermadi") }
      Thread.sleep(forTimeInterval: 0.002)
    }
  }

  private func pixels(_ rgba: Data) throws -> CVPixelBuffer {
    guard rgba.count == width * height * 4 else { throw VideoError("Kadr o'lchami noto'g'ri") }
    var created: CVPixelBuffer?
    guard let pool = adaptor.pixelBufferPool,
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &created) == kCVReturnSuccess,
      let buffer = created
    else { throw writer.error ?? VideoError("Kadr xotirasi yo'q") }

    // Rang shu holicha yozilsin, tizim uni qayta hisoblamasin.
    for (key, value) in [
      (kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2),
      (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2),
      (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
    ] {
      CVBufferSetAttachment(buffer, key, value, .shouldPropagate)
    }

    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    let status = rgba.withUnsafeBytes { bytes -> vImage_Error in
      var source = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: bytes.baseAddress!),
        height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
      var target = vImage_Buffer(
        data: CVPixelBufferGetBaseAddress(buffer),
        height: vImagePixelCount(height), width: vImagePixelCount(width),
        rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      // RGBA -> BGRA.
      return vImagePermuteChannels_ARGB8888(
        &source, &target, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags))
    }
    guard status == kvImageNoError else { throw VideoError("Kadr o'girilmadi") }
    return buffer
  }
}

/// PCM'ni bo'lak-bo'lak beradi, uni AAC'ga yozuvchining o'zi o'giradi.
final class SoundTrack {
  let input: AVAssetWriterInput
  private let pcm: Data
  private let rate: Int
  private let count: Int
  private let format: CMAudioFormatDescription
  private var offset = 0

  init(pcm: Data, rate: Int, writer: AVAssetWriter) throws {
    self.pcm = pcm
    self.rate = rate
    count = pcm.count / 2
    var description = AudioStreamBasicDescription(
      mSampleRate: Double(rate), mFormatID: kAudioFormatLinearPCM,
      mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
      mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2,
      mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
    var created: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(
      allocator: nil, asbd: &description, layoutSize: 0, layout: nil,
      magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &created)
    guard let created else { throw VideoError("Ovoz formati yaratilmadi") }
    format = created

    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: rate,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: 96_000,
    ]
    guard writer.canApply(outputSettings: settings, forMediaType: .audio) else {
      throw VideoError("Ovoz sozlamasi qabul qilinmadi")
    }
    input = AVAssetWriterInput(
      mediaType: .audio, outputSettings: settings, sourceFormatHint: created)
    input.expectsMediaDataInRealTime = false
    guard writer.canAdd(input) else { throw VideoError("Ovoz yo'li qo'shilmadi") }
    writer.add(input)
  }

  var isDone: Bool { offset >= count }

  /// Keyingi bo'lakning vaqti.
  var time: CMTime { CMTime(value: CMTimeValue(offset), timescale: CMTimeScale(rate)) }

  func writeNext() throws {
    let samples = min(4096, count - offset)
    let size = samples * 2
    var block: CMBlockBuffer?
    guard
      CMBlockBufferCreateWithMemoryBlock(
        allocator: nil, memoryBlock: nil, blockLength: size, blockAllocator: nil,
        customBlockSource: nil, offsetToData: 0, dataLength: size,
        flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == noErr,
      let block
    else { throw VideoError("Ovoz xotirasi yo'q") }
    let copied = pcm.withUnsafeBytes {
      CMBlockBufferReplaceDataBytes(
        with: $0.baseAddress! + offset * 2, blockBuffer: block,
        offsetIntoDestination: 0, dataLength: size)
    }
    var sample: CMSampleBuffer?
    guard copied == noErr,
      CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: samples,
        presentationTimeStamp: time, packetDescriptions: nil, sampleBufferOut: &sample) == noErr,
      let sample, input.append(sample)
    else { throw VideoError("Ovoz yozilmadi") }
    offset += samples
  }
}
