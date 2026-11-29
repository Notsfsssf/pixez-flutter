#pragma once

#include <Windows.h>
#include <winrt/windows.foundation.h>
#include "messages.g.h"

class Document : public pixez_document::DocumentApi
{
private:
  HWND window_ = nullptr;

  using BoolReply = std::function<void(pixez_document::ErrorOr<bool>)>;
  using PermissionReply = std::function<void(pixez_document::ErrorOr<std::optional<bool>>)>;
  using PathReply = std::function<void(pixez_document::ErrorOr<std::optional<std::string>>)>;

  void Save(const std::vector<uint8_t>& data, const std::string& name,
            int64_t save_mode, bool clear_old, BoolReply result) override;
  void SaveFromPath(const std::string& source_path, const std::string& name,
                    int64_t save_mode, bool clear_old, BoolReply result) override;
  void OpenSave(const std::vector<uint8_t>& data, const std::string& name,
                BoolReply result) override;
  pixez_document::ErrorOr<std::optional<bool>> PermissionStatus() override;
  void RequestPermission(PermissionReply result) override;
  void Exist(const std::string& name, int64_t save_mode, BoolReply result) override;
  void GetPath(int64_t save_mode, PathReply result) override;
  void ChoiceFolder(int64_t save_mode, PathReply result) override;

  static winrt::Windows::Foundation::IAsyncOperation<bool> SaveAsync(const std::vector<uint8_t> &data, winrt::hstring fileName);
  static winrt::Windows::Foundation::IAsyncOperation<bool> OpenSaveAsync(const std::vector<uint8_t> &data, winrt::hstring fileName, HWND hWnd);
  static winrt::Windows::Foundation::IAsyncOperation<bool> ExistAsync(winrt::hstring fileName);
  static winrt::Windows::Foundation::IAsyncOperation<winrt::hstring> GetPathAsync();
  static winrt::Windows::Foundation::IAsyncOperation<winrt::hstring> ChoiceFolderAsync(HWND hWnd);

public:
  static void Initialize(flutter::BinaryMessenger* messenger, HWND hWnd);
};
