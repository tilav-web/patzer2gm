#include "news_channel.h"

#include <appmodel.h>
#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.h>

#include <string>

using flutter::EncodableMap;
using flutter::EncodableValue;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;
using winrt::Windows::UI::Notifications::ToastTemplateType;

namespace {

constexpr const wchar_t kAppId[] = L"Patzer2GM";
constexpr const wchar_t kAppKey[] =
    L"Software\\Classes\\AppUserModelId\\Patzer2GM";

// Microsoft Store'dan o'rnatilganmi: unda nom va belgi paketning o'zida bor.
bool IsPackaged() {
  UINT32 length = 0;
  return GetCurrentPackageFullName(&length, nullptr) !=
         APPMODEL_ERROR_NO_PACKAGE;
}

// Do'kondan o'rnatilmagan dastur bildirishnomada shu nom bilan chiqadi.
void RegisterName() {
  RegSetKeyValueW(HKEY_CURRENT_USER, kAppKey, L"DisplayName", REG_SZ, kAppId,
                  sizeof(kAppId));
}

winrt::hstring TextOf(const EncodableMap& values, const char* key) {
  const auto found = values.find(EncodableValue(key));
  if (found == values.end()) return {};
  const auto* text = std::get_if<std::string>(&found->second);
  return text ? winrt::to_hstring(*text) : winrt::hstring();
}

void Show(const EncodableMap& values, HWND window) {
  const auto xml = ToastNotificationManager::GetTemplateContent(
      ToastTemplateType::ToastText02);
  const auto lines = xml.GetElementsByTagName(L"text");
  lines.Item(0).AppendChild(xml.CreateTextNode(TextOf(values, "title")));
  lines.Item(1).AppendChild(xml.CreateTextNode(TextOf(values, "text")));
  const ToastNotification toast(xml);
  toast.Activated([window](const auto&, const auto&) {
    PostMessageW(window, NewsChannel::kOpenMessage, 0, 0);
  });
  if (IsPackaged()) {
    ToastNotificationManager::CreateToastNotifier().Show(toast);
  } else {
    RegisterName();
    ToastNotificationManager::CreateToastNotifier(kAppId).Show(toast);
  }
}

}  // namespace

NewsChannel::NewsChannel(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window),
      channel_(std::make_unique<flutter::MethodChannel<EncodableValue>>(
          messenger, "patzer2gm/news",
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler([window](const auto& call, auto result) {
    const auto* values = std::get_if<EncodableMap>(call.arguments());
    if (call.method_name() != "show" || !values) {
      result->NotImplemented();
      return;
    }
    try {
      Show(*values, window);
      result->Success();
    } catch (const winrt::hresult_error& error) {
      result->Error("news", winrt::to_string(error.message()));
    }
  });
}

void NewsChannel::OnOpen() {
  if (IsIconic(window_)) ShowWindow(window_, SW_RESTORE);
  SetForegroundWindow(window_);
  channel_->InvokeMethod("open", nullptr);
}
