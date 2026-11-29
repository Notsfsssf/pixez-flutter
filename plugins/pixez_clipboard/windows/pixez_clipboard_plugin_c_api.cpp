#include "pixez_clipboard/pixez_clipboard_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "clipboard_plugin.h"

void PixezClipboardPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  Clipboard::Initialize(messenger);
}
