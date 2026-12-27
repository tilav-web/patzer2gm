#ifndef RUNNER_NEWS_CHANNEL_H_
#define RUNNER_NEWS_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Yangilik haqida Windows bildirishnomasini ko'rsatadi.
class NewsChannel {
 public:
  // Bildirishnoma boshqa oqimda bosiladi, shuning uchun oynaga xabar yuboriladi.
  static constexpr UINT kOpenMessage = WM_APP + 41;

  NewsChannel(flutter::BinaryMessenger* messenger, HWND window);

  NewsChannel(const NewsChannel&) = delete;
  NewsChannel& operator=(const NewsChannel&) = delete;

  // Oynani oldinga chiqaradi va yangiliklarni ochadi.
  void OnOpen();

 private:
  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_NEWS_CHANNEL_H_
