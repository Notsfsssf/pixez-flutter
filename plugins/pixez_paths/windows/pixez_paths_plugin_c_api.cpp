#include "pixez_paths/pixez_paths_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include <string>

#include "messages.g.h"

namespace {
std::string application_support_directory;

class Paths : public pixez_paths::PathsApi {
  std::optional<pixez_paths::FlutterError> SetApplicationSupportDirectory(
      const std::string& path) override {
    application_support_directory = path;
    return std::nullopt;
  }
};
}

const char* pixez_application_support_directory() {
  return application_support_directory.c_str();
}

void PixezPathsPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  auto* plugin_registrar = flutter::PluginRegistrarManager::GetInstance()
                              ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  auto* messenger = plugin_registrar->messenger();
  static Paths api;
  pixez_paths::PathsApi::SetUp(messenger, &api);
}
