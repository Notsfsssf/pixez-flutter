#include "clipboard_plugin.h"

#include <Windows.h>
#include <winrt/windows.applicationmodel.datatransfer.h>
#include <winrt/windows.foundation.collections.h>
#include <winrt/windows.graphics.imaging.h>
#include <winrt/windows.storage.h>
#include <winrt/windows.storage.streams.h>

using namespace std;
using namespace flutter;
using namespace winrt;
using namespace Windows::Foundation;
using namespace Windows::Storage;
using namespace Windows::Storage::Streams;
using namespace Windows::Graphics::Imaging;

typedef Windows::ApplicationModel::DataTransfer::Clipboard WinRTClipboard;
typedef Windows::ApplicationModel::DataTransfer::DataPackage DataPackage;
typedef Windows::ApplicationModel::DataTransfer::DataPackageOperation DataPackageOperation;

void Clipboard::Initialize(BinaryMessenger* messenger)
{
  static Clipboard api;
  ClipboardApi::SetUp(messenger, &api);
}

void Clipboard::CopyImageFromByteArray(const vector<uint8_t>& data, CopyReply result)
{
  CopyAndReply(data, std::move(result));
}

fire_and_forget Clipboard::CopyAndReply(vector<uint8_t> data, CopyReply result)
{
  try
  {
    co_await CopyImageFromByteArrayAsync(std::move(data));
    result(nullopt);
  }
  catch (hresult_error const& error)
  {
    result(pixez_clipboard::FlutterError("COPY_FAILED", to_string(error.message())));
  }
  catch (...)
  {
    result(pixez_clipboard::FlutterError("COPY_FAILED", "Failed to write image to clipboard"));
  }
}

IAsyncAction Clipboard::CopyImageFromByteArrayAsync(vector<uint8_t> data)
{
  const auto stream = InMemoryRandomAccessStream();
  DataWriter writer{stream};
  writer.WriteBytes(data);
  co_await writer.StoreAsync();
  co_await writer.FlushAsync();

  stream.Seek(0);
  
  const auto reference = RandomAccessStreamReference::CreateFromStream(stream);

  const DataPackage content{};
  content.RequestedOperation(DataPackageOperation::Copy);
  content.SetBitmap(reference);
  WinRTClipboard::SetContent(content);
  WinRTClipboard::Flush();

  stream.Close();
}
