#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Asosiy oynaning oxirgi joyi reestrda turadi: u Dart ishga tushishidan oldin
// kerak, aks holda oyna ko'z oldida sakraydi.
constexpr const wchar_t kSettingsKey[] = L"Software\\Patzer2GM";
constexpr const wchar_t kPlacementValue[] = L"MainWindow";

void SavePlacement(HWND window) {
  WINDOWPLACEMENT placement{};
  placement.length = sizeof(placement);
  if (GetWindowPlacement(window, &placement)) {
    RegSetKeyValueW(HKEY_CURRENT_USER, kSettingsKey, kPlacementValue,
                    REG_BINARY, &placement, sizeof(placement));
  }
}

// Kattalashtirilgan bo'lsa `true`. Ekranda ko'rinmaydigan joyni (masalan,
// monitor uzilgan) Windows o'zi tuzatadi.
bool RestorePlacement(HWND window) {
  WINDOWPLACEMENT placement{};
  DWORD size = sizeof(placement);
  if (RegGetValueW(HKEY_CURRENT_USER, kSettingsKey, kPlacementValue,
                   RRF_RT_REG_BINARY, nullptr, &placement,
                   &size) != ERROR_SUCCESS ||
      size != sizeof(placement) || placement.length != sizeof(placement)) {
    return false;
  }
  const bool maximized =
      placement.showCmd == SW_SHOWMAXIMIZED ||
      (placement.showCmd == SW_SHOWMINIMIZED &&
       (placement.flags & WPF_RESTORETOMAXIMIZED) != 0);
  placement.flags = 0;
  placement.showCmd = SW_HIDE;
  // Boshqa masshtabli monitorga o'tganda o'lcham o'zgaradi, ikkinchi marta
  // aynan saqlangani qoladi.
  SetWindowPlacement(window, &placement);
  SetWindowPlacement(window, &placement);
  return maximized;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  maximized_ = RestorePlacement(GetHandle());

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  video_channel_ = std::make_unique<VideoChannel>(
      flutter_controller_->engine()->messenger());
  news_channel_ = std::make_unique<NewsChannel>(
      flutter_controller_->engine()->messenger(), GetHandle());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (maximized_) {
      ShowWindow(GetHandle(), SW_SHOWMAXIMIZED);
    } else {
      this->Show();
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  news_channel_ = nullptr;
  video_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_CLOSE || (message == WM_ENDSESSION && wparam)) {
    SavePlacement(hwnd);
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case NewsChannel::kOpenMessage:
      if (news_channel_) news_channel_->OnOpen();
      return 0;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
