#include "win32_plugin.h"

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

void Win32::Initialize(BinaryMessenger* messenger)
{
  static Win32 api;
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
