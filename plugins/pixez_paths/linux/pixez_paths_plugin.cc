#include "pixez_paths/pixez_paths_plugin.h"

#include <string>

#include "messages.g.h"

namespace {
std::string application_support_directory;
}

const char* pixez_application_support_directory() {
  return application_support_directory.c_str();
}

void pixez_paths_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  static const PixezPathsPathsApiVTable handlers = {
      [](const gchar* path, gpointer) {
        application_support_directory = path;
        return pixez_paths_paths_api_set_application_support_directory_response_new();
      },
  };
  pixez_paths_paths_api_set_method_handlers(
      fl_plugin_registrar_get_messenger(registrar), nullptr, &handlers, nullptr, nullptr);
}
