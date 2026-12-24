#include "pixez_single_instance/pixez_single_instance_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "single_instance_plugin.h"

HANDLE PixezAcquireInstance(const std::vector<std::string>& arguments) {
  std::string forwarded_arguments;
  for (const auto& argument : arguments) {
    forwarded_arguments += argument;
    forwarded_arguments += '\n';
  }
  return SingleInstance::SetMutex(forwarded_arguments.c_str());
}

void PixezSingleInstancePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  SingleInstance::Initialize(messenger, &flutter::StandardMethodCodec::GetInstance());
}
