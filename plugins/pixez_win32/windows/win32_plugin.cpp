#include "win32_plugin.h"

#include <dwmapi.h>
#include <shlobj.h>
#include <winrt/windows.foundation.h>
#include <winrt/windows.foundation.collections.h>
#include <winrt/windows.storage.h>

#include <pixez_paths/pixez_paths_plugin_c_api.h>

using namespace std;
using namespace flutter;

using namespace winrt;
using namespace Windows::Foundation;
using namespace Windows::Storage;

void Win32::Initialize(BinaryMessenger* messenger, HWND hwnd)
{
  static Win32 api;
  api._hwnd = hwnd;
  Win32Api::SetUp(messenger, &api);
}

void Win32::MigrationAppData(MigrationReply result)
{
  MigrateAndReply(std::move(result));
}

fire_and_forget Win32::MigrateAndReply(MigrationReply result)
{
  try
  {
    co_await MigrationAppDataAsync();
    result(nullopt);
  }
  catch (hresult_error const& error)
  {
    result(pixez_win32::FlutterError("migration_failed", to_string(error.message())));
  }
  catch (exception const& error)
  {
    result(pixez_win32::FlutterError("migration_failed", error.what()));
  }
  catch (...)
  {
    result(pixez_win32::FlutterError("migration_failed", "An unknown error occurred."));
  }
}

pixez_win32::ErrorOr<bool> Win32::IsBuildOrGreater(int64_t build)
{
  if (build < 0 || build > MAXDWORD)
    return false;
  OSVERSIONINFOEX lpVersionInformation{};
  lpVersionInformation.dwOSVersionInfoSize = sizeof(lpVersionInformation);
  lpVersionInformation.dwBuildNumber = static_cast<DWORD>(build);

  auto dwlConditionMask = VerSetConditionMask(
      0,
      VER_BUILDNUMBER,
      VER_GREATER_EQUAL);

  return VerifyVersionInfo(
             &lpVersionInformation,
             VER_BUILDNUMBER,
             dwlConditionMask) ==
         TRUE;
}

bool CreateDirectoryRecursive(hstring const &path)
{
  auto result = SHCreateDirectoryExW(
      nullptr,
      path.c_str(),
      nullptr);

  return result == ERROR_SUCCESS ||
         result == ERROR_ALREADY_EXISTS;
}

IAsyncAction Win32::MigrationAppDataAsync()
{
  const winrt::hstring newPathStr = winrt::to_hstring(pixez_application_support_directory());

  if (newPathStr.empty())
    co_return;

  const auto appDataPath =
      winrt::Windows::Storage::UserDataPaths::GetDefault()
          .RoamingAppData();

  const winrt::hstring oldPathStr = appDataPath + L"\\PixEz";

  if (oldPathStr == newPathStr)
    co_return;

  // 检查旧目录
  StorageFolder appDataFolder =
      co_await StorageFolder::GetFolderFromPathAsync(appDataPath);

  auto oldItem = co_await appDataFolder.TryGetItemAsync(L"PixEz");

  if (!oldItem || !oldItem.IsOfType(StorageItemTypes::Folder))
    co_return;

  StorageFolder oldFolder = oldItem.as<StorageFolder>();

  if (!CreateDirectoryRecursive(newPathStr))
    co_return;

  StorageFolder newFolder =
      co_await StorageFolder::GetFolderFromPathAsync(newPathStr);

  // 复制文件
  bool copySuccess = true;
  for (auto const &item : co_await oldFolder.GetItemsAsync())
  {
    if (!item.IsOfType(StorageItemTypes::File))
      continue;

    auto file = item.as<StorageFile>();

    try
    {
      co_await file.CopyAsync(
          newFolder,
          file.Name(),
          NameCollisionOption::FailIfExists);
    }
    catch (...)
    {
      // 已存在或复制失败
      copySuccess = false;
    }
  }

  if (!copySuccess)
    co_return;

  try
  {
    co_await oldFolder.DeleteAsync();
  }
  catch (...)
  {
  }
}


namespace {
constexpr DWORD kDwmwaUseImmersiveDarkMode = 20;
constexpr DWORD kDwmwaSystemBackdropType = 38;
constexpr DWORD kDwmwaMicaEffect = 1029;

enum DwmSystemBackdropType {
  kDwmsbtAuto = 0,
  kDwmsbtNone = 1,
  kDwmsbtMainWindow = 2,
  kDwmsbtTransientWindow = 3,
  kDwmsbtTabbedWindow = 4,
};

bool CheckBuildOrGreater(DWORD build) {
  OSVERSIONINFOEX lpVersionInformation{};
  lpVersionInformation.dwOSVersionInfoSize = sizeof(lpVersionInformation);
  lpVersionInformation.dwBuildNumber = build;
  auto dwlConditionMask = VerSetConditionMask(0, VER_BUILDNUMBER, VER_GREATER_EQUAL);
  return VerifyVersionInfo(&lpVersionInformation, VER_BUILDNUMBER, dwlConditionMask) == TRUE;
}
}  // namespace

std::optional<pixez_win32::FlutterError> Win32::SetEffect(
    const pixez_win32::WindowEffect& effect, bool dark) {
  if (!_hwnd) {
    return pixez_win32::FlutterError("invalid_hwnd", "Window handle is null.");
  }

  HWND root_hwnd = GetAncestor(_hwnd, GA_ROOT);
  if (!root_hwnd) {
    root_hwnd = _hwnd;
  }

  BOOL dark_mode = dark ? TRUE : FALSE;
  DwmSetWindowAttribute(root_hwnd, kDwmwaUseImmersiveDarkMode, &dark_mode, sizeof(dark_mode));

  MARGINS margins = (effect == pixez_win32::WindowEffect::kDisabled)
                        ? MARGINS{0, 0, 0, 0}
                        : MARGINS{-1, -1, -1, -1};
  DwmExtendFrameIntoClientArea(root_hwnd, &margins);

  if (CheckBuildOrGreater(22523)) {
    int backdrop_type = kDwmsbtNone;
    switch (effect) {
      case pixez_win32::WindowEffect::kDisabled:
        backdrop_type = kDwmsbtNone;
        break;
      case pixez_win32::WindowEffect::kTabbed:
        backdrop_type = kDwmsbtTabbedWindow;
        break;
      case pixez_win32::WindowEffect::kMica:
        backdrop_type = kDwmsbtMainWindow;
        break;
      case pixez_win32::WindowEffect::kAcrylic:
        backdrop_type = kDwmsbtTransientWindow;
        break;
    }
    DwmSetWindowAttribute(root_hwnd, kDwmwaSystemBackdropType, &backdrop_type, sizeof(backdrop_type));
  } else if (CheckBuildOrGreater(22000)) {
    BOOL mica_effect = (effect == pixez_win32::WindowEffect::kMica ||
                        effect == pixez_win32::WindowEffect::kTabbed)
                           ? TRUE
                           : FALSE;
    DwmSetWindowAttribute(root_hwnd, kDwmwaMicaEffect, &mica_effect, sizeof(mica_effect));
  }

  return std::nullopt;
}

std::optional<pixez_win32::FlutterError> Win32::HideWindowControls() {
  if (!_hwnd) {
    return pixez_win32::FlutterError("invalid_hwnd", "Window handle is null.");
  }

  HWND root_hwnd = GetAncestor(_hwnd, GA_ROOT);
  if (!root_hwnd) {
    root_hwnd = _hwnd;
  }

  LONG style = GetWindowLong(root_hwnd, GWL_STYLE);
  SetWindowLong(root_hwnd, GWL_STYLE, style & ~WS_SYSMENU);
  SetWindowPos(root_hwnd, nullptr, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED);

  return std::nullopt;
}
