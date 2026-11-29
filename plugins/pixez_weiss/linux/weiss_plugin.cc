#include "weiss_plugin.h"

#include "messages.g.h"

void Weiss::Initialize(FlPluginRegistrar* registrar) {
  static const PixezWeissWeissApiVTable handlers = {
      [](const gchar*, const gchar*, gpointer) {
        return pixez_weiss_weiss_api_start_response_new();
      },
      [](gpointer) { return pixez_weiss_weiss_api_stop_response_new(); },
      [](gpointer) { return pixez_weiss_weiss_api_proxy_response_new(); },
  };
  pixez_weiss_weiss_api_set_method_handlers(fl_plugin_registrar_get_messenger(registrar),
                                     nullptr, &handlers, nullptr, nullptr);
}
