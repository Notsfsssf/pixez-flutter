#pragma once

#include <winrt/windows.foundation.h>
#include "messages.g.h"

class Clipboard : public pixez_clipboard::ClipboardApi
{
private:
  using CopyReply = std::function<void(std::optional<pixez_clipboard::FlutterError>)>;
  static winrt::Windows::Foundation::IAsyncAction CopyImageFromByteArrayAsync(std::vector<uint8_t> data);
  static winrt::fire_and_forget CopyAndReply(std::vector<uint8_t> data, CopyReply result);
  void CopyImageFromByteArray(const std::vector<uint8_t>& data, CopyReply result) override;

public:
  static void Initialize(flutter::BinaryMessenger* messenger);
};
