#pragma once

#include <Windows.h>

#include <winrt/windows.foundation.h>
#include "messages.g.h"

class Win32 : public pixez_win32::Win32Api
{
private:
  HWND _hwnd = nullptr;
  using MigrationReply = std::function<void(std::optional<pixez_win32::FlutterError>)>;
  pixez_win32::ErrorOr<bool> IsBuildOrGreater(int64_t build) override;
  void MigrationAppData(MigrationReply result) override;
  std::optional<pixez_win32::FlutterError> SetEffect(const pixez_win32::WindowEffect& effect, bool dark) override;
  std::optional<pixez_win32::FlutterError> HideWindowControls() override;
  static winrt::fire_and_forget MigrateAndReply(MigrationReply result);
  static winrt::Windows::Foundation::IAsyncAction MigrationAppDataAsync();

public:
  static void Initialize(flutter::BinaryMessenger* messenger, HWND hwnd);
};
