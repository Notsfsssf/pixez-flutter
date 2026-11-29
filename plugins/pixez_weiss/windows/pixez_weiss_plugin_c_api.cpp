#include "pixez_weiss/pixez_weiss_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "weiss_plugin.h"

void PixezWeissPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  Weiss::Initialize(messenger);
}
