#include "video_channel.h"

#include <windows.h>

#include <codecapi.h>
#include <flutter/standard_method_codec.h>
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wrl/client.h>

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

using flutter::EncodableMap;
using flutter::EncodableValue;
using Microsoft::WRL::ComPtr;

namespace {

void Check(HRESULT hr, const char* step) {
  if (SUCCEEDED(hr)) return;
  char text[96];
  std::snprintf(text, sizeof(text), "%s: 0x%08lX", step,
                static_cast<unsigned long>(hr));
  throw std::runtime_error(text);
}

std::wstring Wide(const std::string& text) {
  const int size = static_cast<int>(text.size());
  const int length =
      MultiByteToWideChar(CP_UTF8, 0, text.data(), size, nullptr, 0);
  std::wstring result(length, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(), size, result.data(), length);
  return result;
}

}  // namespace

class VideoEncoder {
 public:
  VideoEncoder(const std::string& path, UINT32 width, UINT32 height, UINT32 fps,
               std::vector<uint8_t> sound, UINT32 sound_rate)
      : path_(Wide(path)),
        width_(width),
        height_(height),
        fps_(fps),
        sound_(std::move(sound)),
        sound_rate_(sound_rate) {
    Check(MFStartup(MF_VERSION, MFSTARTUP_LITE), "MFStartup");
    try {
      Open();
    } catch (...) {
      Close();
      DeleteFileW(path_.c_str());
      throw;
    }
  }

  ~VideoEncoder() { Close(); }

  void Add(const std::vector<uint8_t>& rgba, int repeat) {
    if (rgba.size() != static_cast<size_t>(width_) * height_ * 4) {
      throw std::runtime_error("Kadr hajmi noto'g'ri");
    }
    const DWORD size = width_ * height_ * 3 / 2;
    ComPtr<IMFMediaBuffer> buffer;
    Check(MFCreateMemoryBuffer(size, &buffer), "MFCreateMemoryBuffer");
    BYTE* data = nullptr;
    Check(buffer->Lock(&data, nullptr, nullptr), "Lock");
    Convert(rgba.data(), data);
    buffer->Unlock();
    Check(buffer->SetCurrentLength(size), "SetCurrentLength");
    for (int i = 0; i < repeat; i++) {
      AddSound();
      ComPtr<IMFSample> sample;
      Check(MFCreateSample(&sample), "MFCreateSample");
      Check(sample->AddBuffer(buffer.Get()), "AddBuffer");
      const LONGLONG start = Time(frames_);
      Check(sample->SetSampleTime(start), "SetSampleTime");
      Check(sample->SetSampleDuration(Time(++frames_) - start),
            "SetSampleDuration");
      Check(writer_->WriteSample(stream_, sample.Get()), "WriteSample");
    }
  }

  void Finish() { Check(writer_->Finalize(), "Finalize"); }

  void Cancel() {
    Close();
    DeleteFileW(path_.c_str());
  }

 private:
  // Navbatdagi kadrga to'g'ri keladigan ovoz. Yozuvchi oqimlarni tenglashtirib
  // turadi: biri oldinlab ketsa, kutib qoladi.
  void AddSound() {
    const size_t from = SoundOffset(frames_);
    const size_t to = SoundOffset(frames_ + 1);
    if (from >= to) return;
    const DWORD size = static_cast<DWORD>(to - from);
    ComPtr<IMFMediaBuffer> buffer;
    Check(MFCreateMemoryBuffer(size, &buffer), "MFCreateMemoryBuffer");
    BYTE* data = nullptr;
    Check(buffer->Lock(&data, nullptr, nullptr), "Lock");
    std::copy(sound_.begin() + from, sound_.begin() + to, data);
    buffer->Unlock();
    Check(buffer->SetCurrentLength(size), "SetCurrentLength");
    ComPtr<IMFSample> sample;
    Check(MFCreateSample(&sample), "MFCreateSample");
    Check(sample->AddBuffer(buffer.Get()), "AddBuffer");
    Check(sample->SetSampleTime(SoundTime(from)), "SetSampleTime");
    Check(sample->SetSampleDuration(SoundTime(to) - SoundTime(from)),
          "SetSampleDuration");
    Check(writer_->WriteSample(sound_stream_, sample.Get()), "WriteSample");
  }

  size_t SoundOffset(LONGLONG frame) const {
    return std::min(sound_.size(),
                    static_cast<size_t>(frame * sound_rate_ / fps_) * 2);
  }

  LONGLONG SoundTime(size_t offset) const {
    return static_cast<LONGLONG>(offset / 2) * 10000000 / sound_rate_;
  }

  LONGLONG Time(LONGLONG frame) const { return frame * 10000000 / fps_; }

  void Describe(IMFMediaType* type, const GUID& format) {
    Check(type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video), "turi");
    Check(type->SetGUID(MF_MT_SUBTYPE, format), "turi");
    Check(type->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive),
          "turi");
    Check(MFSetAttributeSize(type, MF_MT_FRAME_SIZE, width_, height_), "turi");
    Check(MFSetAttributeRatio(type, MF_MT_FRAME_RATE, fps_, 1), "turi");
    Check(MFSetAttributeRatio(type, MF_MT_PIXEL_ASPECT_RATIO, 1, 1), "turi");
    Check(type->SetUINT32(MF_MT_VIDEO_PRIMARIES, MFVideoPrimaries_BT709),
          "turi");
    Check(type->SetUINT32(MF_MT_TRANSFER_FUNCTION, MFVideoTransFunc_709),
          "turi");
    Check(type->SetUINT32(MF_MT_YUV_MATRIX, MFVideoTransferMatrix_BT709),
          "turi");
    Check(type->SetUINT32(MF_MT_VIDEO_NOMINAL_RANGE, MFNominalRange_16_235),
          "turi");
  }

  void DescribeSound(IMFMediaType* type, const GUID& format,
                     UINT32 bytes_per_second) {
    Check(type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio), "ovoz turi");
    Check(type->SetGUID(MF_MT_SUBTYPE, format), "ovoz turi");
    Check(type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16), "ovoz turi");
    Check(type->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, sound_rate_),
          "ovoz turi");
    Check(type->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, 1), "ovoz turi");
    Check(type->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, bytes_per_second),
          "ovoz turi");
  }

  void OpenSound() {
    ComPtr<IMFMediaType> output;
    Check(MFCreateMediaType(&output), "MFCreateMediaType");
    // 128 kbit/s.
    DescribeSound(output.Get(), MFAudioFormat_AAC, 16000);
    Check(writer_->AddStream(output.Get(), &sound_stream_), "AddStream");
    ComPtr<IMFMediaType> input;
    Check(MFCreateMediaType(&input), "MFCreateMediaType");
    DescribeSound(input.Get(), MFAudioFormat_PCM, sound_rate_ * 2);
    Check(input->SetUINT32(MF_MT_AUDIO_BLOCK_ALIGNMENT, 2), "ovoz turi");
    Check(writer_->SetInputMediaType(sound_stream_, input.Get(), nullptr),
          "SetInputMediaType");
  }

  void Open() {
    Check(MFCreateSinkWriterFromURL(path_.c_str(), nullptr, nullptr, &writer_),
          "MFCreateSinkWriterFromURL");
    ComPtr<IMFMediaType> output;
    Check(MFCreateMediaType(&output), "MFCreateMediaType");
    Describe(output.Get(), MFVideoFormat_H264);
    Check(output->SetUINT32(MF_MT_AVG_BITRATE, width_ * height_ * 4),
          "bitrate");
    Check(output->SetUINT32(MF_MT_MPEG2_PROFILE, eAVEncH264VProfile_Main),
          "profile");
    Check(writer_->AddStream(output.Get(), &stream_), "AddStream");
    ComPtr<IMFMediaType> input;
    Check(MFCreateMediaType(&input), "MFCreateMediaType");
    Describe(input.Get(), MFVideoFormat_NV12);
    Check(writer_->SetInputMediaType(stream_, input.Get(), nullptr),
          "SetInputMediaType");
    if (!sound_.empty()) OpenSound();
    Check(writer_->BeginWriting(), "BeginWriting");
  }

  void Close() {
    if (closed_) return;
    closed_ = true;
    writer_.Reset();
    MFShutdown();
  }

  // BT.709, 16..235. Rang har 2x2 kvadratning chap yuqori pikselidan.
  void Convert(const uint8_t* rgba, uint8_t* out) const {
    uint8_t* chroma = out + static_cast<size_t>(width_) * height_;
    for (UINT32 y = 0; y < height_; y++) {
      for (UINT32 x = 0; x < width_; x++) {
        const int r = rgba[0], g = rgba[1], b = rgba[2];
        rgba += 4;
        *out++ = static_cast<uint8_t>(
            16 + ((47 * r + 157 * g + 16 * b + 128) >> 8));
        if (((x | y) & 1) == 0) {
          *chroma++ = static_cast<uint8_t>(
              128 + ((-26 * r - 86 * g + 112 * b + 128) >> 8));
          *chroma++ = static_cast<uint8_t>(
              128 + ((112 * r - 102 * g - 10 * b + 128) >> 8));
        }
      }
    }
  }

  std::wstring path_;
  UINT32 width_;
  UINT32 height_;
  UINT32 fps_;
  std::vector<uint8_t> sound_;
  UINT32 sound_rate_;
  ComPtr<IMFSinkWriter> writer_;
  DWORD stream_ = 0;
  DWORD sound_stream_ = 0;
  LONGLONG frames_ = 0;
  bool closed_ = false;
};

VideoChannel::VideoChannel(flutter::BinaryMessenger* messenger)
    : channel_(std::make_unique<flutter::MethodChannel<EncodableValue>>(
          messenger, "patzer2gm/video",
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    Handle(call, std::move(result));
  });
}

VideoChannel::~VideoChannel() {
  if (encoder_) encoder_->Cancel();
}

void VideoChannel::Handle(
    const flutter::MethodCall<EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const std::string& method = call.method_name();
  try {
    const auto* arguments =
        call.arguments() ? std::get_if<EncodableMap>(call.arguments())
                         : nullptr;
    const auto number = [&](const char* name) {
      return std::get<int32_t>(arguments->at(EncodableValue(name)));
    };
    if (method == "start" && arguments) {
      if (encoder_) encoder_->Cancel();
      encoder_.reset();
      const auto* sound = std::get_if<std::vector<uint8_t>>(
          &arguments->at(EncodableValue("sound")));
      encoder_ = std::make_unique<VideoEncoder>(
          std::get<std::string>(arguments->at(EncodableValue("path"))),
          number("width"), number("height"), number("fps"),
          sound ? *sound : std::vector<uint8_t>(), number("soundRate"));
    } else if (method == "frame" && arguments && encoder_) {
      encoder_->Add(std::get<std::vector<uint8_t>>(
                        arguments->at(EncodableValue("rgba"))),
                    number("repeat"));
    } else if (method == "finish" && encoder_) {
      const auto encoder = std::move(encoder_);
      encoder->Finish();
    } else if (method == "cancel") {
      if (encoder_) encoder_->Cancel();
      encoder_.reset();
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  } catch (const std::exception& e) {
    result->Error("video", e.what());
  }
}
