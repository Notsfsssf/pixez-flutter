#include "document_plugin.h"
#include "settings.h"

#include <algorithm>
#include <Shobjidl.h>
#include <winrt/windows.data.json.h>
#include <winrt/windows.foundation.h>
#include <winrt/windows.foundation.collections.h>
#include <winrt/windows.storage.h>
#include <winrt/windows.storage.accesscache.h>
#include <winrt/windows.storage.pickers.h>
#include <winrt/windows.storage.search.h>

using namespace std;
using namespace flutter;
using namespace winrt;
using namespace Windows::Data::Json;
using namespace Windows::Foundation;
using namespace Windows::Foundation::Collections;
using namespace Windows::Storage;
using namespace Windows::Storage::AccessCache;
using namespace Windows::Storage::Pickers;

hstring savedFolderToken = L"SavedFolderToken";

template <typename Result, typename Operation>
static fire_and_forget ReplyToOperation(function<void(pixez_document::ErrorOr<Result>)> reply,
                                        Operation operation)
{
  try
  {
    auto value = co_await operation();
    if constexpr (is_same_v<Result, std::optional<string>>)
      reply(Result{to_string(value)});
    else
      reply(value);
  }
  catch (hresult_error const& error)
  {
    reply(pixez_document::FlutterError("document_error", to_string(error.message())));
  }
  catch (...)
  {
    reply(pixez_document::FlutterError("document_error"));
  }
}

void Document::Initialize(BinaryMessenger* messenger, HWND hWnd)
{
  static Document api;
  api.window_ = hWnd;
  DocumentApi::SetUp(messenger, &api);
}

void Document::Save(const vector<uint8_t>& data, const string& name, int64_t,
                    bool, BoolReply result)
{
  ReplyToOperation(std::move(result), [data, name] { return SaveAsync(data, to_hstring(name)); });
}

void Document::SaveFromPath(const string&, const string&, int64_t, bool, BoolReply result)
{
  result(false);
}

void Document::OpenSave(const vector<uint8_t>& data, const string& name, BoolReply result)
{
  ReplyToOperation(std::move(result), [data, name, window = window_] {
    return OpenSaveAsync(data, to_hstring(name), window);
  });
}

pixez_document::ErrorOr<std::optional<bool>> Document::PermissionStatus()
{
  return std::optional<bool>{};
}

void Document::RequestPermission(PermissionReply result)
{
  result(std::optional<bool>{});
}

void Document::Exist(const string& name, int64_t, BoolReply result)
{
  ReplyToOperation(std::move(result), [name] { return ExistAsync(to_hstring(name)); });
}

void Document::GetPath(int64_t, PathReply result)
{
  ReplyToOperation(std::move(result), GetPathAsync);
}

void Document::ChoiceFolder(int64_t, PathReply result)
{
  ReplyToOperation(std::move(result), [window = window_] { return ChoiceFolderAsync(window); });
}

IAsyncOperation<StorageFolder> GetFolderAsync()
{
  auto value = co_await Settings::TryGetValueAsync(savedFolderToken);
  if (value.empty())
  {
    auto folder = KnownFolders::SavedPictures();
    if (!folder)
      folder = KnownFolders::PicturesLibrary();

    folder = co_await folder.CreateFolderAsync(
        L"Pixez",
        CreationCollisionOption::OpenIfExists);

    co_return folder;
  }

  co_return co_await StorageFolder::GetFolderFromPathAsync(value);
}

// File names may contain sub folders ("artist_id/name.jpg" when saving into
// separate folders), but CreateFileAsync only accepts a bare name.
static IAsyncOperation<StorageFolder> CreateParentFoldersAsync(StorageFolder folder, hstring fileName)
{
  wstring path{fileName};
  size_t start = 0;
  size_t end;
  while ((end = path.find(L'/', start)) != wstring::npos)
  {
    if (end > start)
    {
      folder = co_await folder.CreateFolderAsync(
          hstring{path.substr(start, end - start)},
          CreationCollisionOption::OpenIfExists);
    }
    start = end + 1;
  }
  co_return folder;
}

static hstring BaseFileName(hstring fileName)
{
  wstring path{fileName};
  auto pos = path.rfind(L'/');
  if (pos == wstring::npos)
    return fileName;
  return hstring{path.substr(pos + 1)};
}

IAsyncOperation<bool> Document::SaveAsync(const vector<uint8_t> &data, hstring fileName)
{
  auto folder = co_await CreateParentFoldersAsync(co_await GetFolderAsync(), fileName);

  auto file = co_await folder.CreateFileAsync(
      BaseFileName(fileName),
      CreationCollisionOption::ReplaceExisting);
  if (!file)
    co_return false;

  co_await FileIO::WriteBytesAsync(file, data);

  co_return true;
}

IAsyncOperation<bool> Document::OpenSaveAsync(const vector<uint8_t> &data, hstring fileName, HWND hWnd)
{
  wstring fileName1{fileName};
  auto ext = fileName1.substr(fileName1.find(L"."), fileName1.size());
  IVector<hstring> coll{single_threaded_vector<hstring>()};
  coll.Append(ext);

  FileSavePicker picker = {};
  picker.SuggestedFileName(fileName);
  picker.SuggestedStartLocation(PickerLocationId::PicturesLibrary);
  picker.FileTypeChoices().Insert(L"File", coll);

  auto initializeWithWindow{picker.as<::IInitializeWithWindow>()};
  initializeWithWindow->Initialize(hWnd);

  auto file = co_await picker.PickSaveFileAsync();
  if (!file)
    co_return false;

  co_await FileIO::WriteBytesAsync(file, data);

  co_return true;
}

IAsyncOperation<bool> Document::ExistAsync(hstring fileName)
{
  auto folder = co_await GetFolderAsync();

  // TryGetItemAsync accepts a path relative to the folder.
  wstring path{fileName};
  std::replace(path.begin(), path.end(), L'/', L'\\');
  auto item = co_await folder.TryGetItemAsync(hstring{path});

  co_return item != nullptr && item.IsOfType(StorageItemTypes::File);
}

IAsyncOperation<hstring> Document::GetPathAsync()
{
  auto folder = co_await GetFolderAsync();
  co_return folder.Path();
}

IAsyncOperation<hstring> Document::ChoiceFolderAsync(HWND hWnd)
{
  FolderPicker picker = {};
  picker.SuggestedStartLocation(PickerLocationId::PicturesLibrary);
  picker.FileTypeFilter().Append(L"*");

  auto initializeWithWindow{picker.as<::IInitializeWithWindow>()};
  initializeWithWindow->Initialize(hWnd);

  auto folder = co_await picker.PickSingleFolderAsync();
  if (!folder)
  {
    folder = co_await GetFolderAsync();
    co_return folder.Path();
  }
  co_await Settings::SetValueAsync(savedFolderToken, folder.Path());

  co_return folder.Path();
}
