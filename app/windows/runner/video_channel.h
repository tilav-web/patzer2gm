#ifndef RUNNER_VIDEO_CHANNEL_H_
#define RUNNER_VIDEO_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

class VideoEncoder;

// RGBA kadrlardan Media Foundation yordamida H.264 MP4 yasaydi.
class VideoChannel {
 public:
  explicit VideoChannel(flutter::BinaryMessenger* messenger);
  ~VideoChannel();

  VideoChannel(const VideoChannel&) = delete;
  VideoChannel& operator=(const VideoChannel&) = delete;

 private:
  void Handle(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::unique_ptr<VideoEncoder> encoder_;
};

#endif  // RUNNER_VIDEO_CHANNEL_H_
