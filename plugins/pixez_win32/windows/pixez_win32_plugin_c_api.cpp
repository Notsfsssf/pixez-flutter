#include "pixez_win32/pixez_win32_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "win32_plugin.h"

void PixezWin32PluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  HWND hwnd = plugin_registrar->GetView()->GetNativeWindow();
  Win32::Initialize(messenger, hwnd);
}
